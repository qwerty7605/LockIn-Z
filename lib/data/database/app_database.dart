import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../domain/models/notebook_page.dart';
import '../../domain/models/page_image.dart';
import '../../domain/models/stroke.dart';
import 'safe_upgrade.dart';
import 'stroke_points_converter.dart';

part 'app_database.g.dart';

// IDs are UUIDs made on the device, so records stay unique when notebooks
// move between devices. Times are stored in UTC as ISO-8601 text (see
// build.yaml), which keeps text ordering the same as time ordering.

/// A notebook: the top-level item the user creates and names.
@DataClassName('NotebookRow')
class Notebooks extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// A PDF imported into a notebook. The app keeps its own copy of the file,
/// named by the ID, and never changes it. Deleting the notebook deletes
/// this record; the repository deletes the copy.
@DataClassName('PdfFileRow')
@TableIndex(name: 'pdf_files_by_notebook', columns: {#notebookId})
class PdfFiles extends Table {
  TextColumn get id => text()();
  TextColumn get notebookId =>
      text().references(Notebooks, #id, onDelete: KeyAction.cascade)();

  /// The file's name when it was imported, like `Lecture 3.pdf`.
  TextColumn get name => text()();
  IntColumn get pageCount => integer()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// One page of a notebook. Deleting the notebook deletes its pages.
@DataClassName('PageRow')
@TableIndex(name: 'pages_by_notebook', columns: {#notebookId, #position})
class Pages extends Table {
  TextColumn get id => text()();
  TextColumn get notebookId =>
      text().references(Notebooks, #id, onDelete: KeyAction.cascade)();

  /// Zero-based place of the page in its notebook.
  IntColumn get position => integer()();
  TextColumn get paper =>
      textEnum<PaperStyle>().withDefault(Constant(PaperStyle.blank.name))();

  /// The space between lines or dots in millimeters, if not the usual one.
  RealColumn get paperSpacing => real().nullable()();

  /// 32-bit ARGB: the paper's color, if not white, and its lines', if not
  /// picked by the app.
  IntColumn get paperColor => integer().nullable()();
  IntColumn get paperLineColor => integer().nullable()();

  /// For a planner notebook's page, its `PlannerTemplate` as JSON.
  TextColumn get paperTemplate => text().nullable()();

  /// For a bookmarked page, its bookmark's name, empty if it has none;
  /// null when the page isn't bookmarked.
  TextColumn get bookmark => text().nullable()();

  /// Size in PDF points.
  RealColumn get width =>
      real().withDefault(const Constant(NotebookPage.a4Width))();
  RealColumn get height =>
      real().withDefault(const Constant(NotebookPage.a4Height))();

  /// The PDF page shown under the ink, for pages imported from a PDF.
  TextColumn get pdfFileId => text().nullable().references(PdfFiles, #id)();

  /// Zero-based page number in that PDF.
  IntColumn get pdfPageIndex => integer().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// A stroke of ink on a page. Deleting the page deletes its strokes.
@DataClassName('StrokeRow')
@TableIndex(name: 'strokes_by_page', columns: {#pageId, #startedAt})
@TableIndex.sql(
  'CREATE INDEX strokes_tape ON strokes (page_id) '
  'WHERE ${AppDatabase.isTapeSql}',
)
class Strokes extends Table {
  TextColumn get id => text()();
  TextColumn get pageId =>
      text().references(Pages, #id, onDelete: KeyAction.cascade)();
  TextColumn get tool => textEnum<StrokeTool>()();

  /// 32-bit ARGB.
  IntColumn get color => integer()();

  /// Base width in page points.
  RealColumn get width => real()();
  BlobColumn get points => blob().map(const StrokePointsConverter())();

  /// For tape, the name of the pattern printed on it.
  TextColumn get pattern => text().nullable()();

  /// For tape, how round its ends are: 0 cut square, 1 a half circle.
  RealColumn get roundEnds => real().withDefault(const Constant(0.0))();

  /// When drawing began. Orders the strokes on a page.
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// An image file a notebook keeps, named by its ID, which its pages show.
@DataClassName('ImageFileRow')
@TableIndex(name: 'image_files_by_notebook', columns: {#notebookId})
class ImageFiles extends Table {
  TextColumn get id => text()();
  TextColumn get notebookId =>
      text().references(Notebooks, #id, onDelete: KeyAction.cascade)();

  /// What the file was called where it came from, like `Screenshot.png`.
  TextColumn get name => text()();
  TextColumn get format => textEnum<ImageFormat>()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// An image on a page.
@DataClassName('PageImageRow')
@TableIndex(name: 'page_images_by_page', columns: {#pageId, #addedAt})
class PageImages extends Table {
  TextColumn get id => text()();
  TextColumn get pageId =>
      text().references(Pages, #id, onDelete: KeyAction.cascade)();
  TextColumn get imageFileId => text().references(ImageFiles, #id)();

  /// The image's frame, in page points from the page's top left: where
  /// the part of the picture it shows is.
  RealColumn get x => real()();
  RealColumn get y => real()();
  RealColumn get width => real()();
  RealColumn get height => real()();

  /// The part of the picture it shows, as shares of the whole picture's
  /// width and height; see ImageCrop.
  RealColumn get cropLeft => real().withDefault(const Constant(0.0))();
  RealColumn get cropTop => real().withDefault(const Constant(0.0))();
  RealColumn get cropRight => real().withDefault(const Constant(1.0))();
  RealColumn get cropBottom => real().withDefault(const Constant(1.0))();

  /// How far it's turned clockwise about its middle, in radians.
  RealColumn get rotation => real().withDefault(const Constant(0.0))();

  /// When it was put on the page. Orders the images on a page: later ones
  /// lie on top.
  DateTimeColumn get addedAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Typed text on a page.
@DataClassName('PageTextRow')
@TableIndex(name: 'page_texts_by_page', columns: {#pageId, #addedAt})
class PageTexts extends Table {
  TextColumn get id => text()();
  TextColumn get pageId =>
      text().references(Pages, #id, onDelete: KeyAction.cascade)();
  TextColumn get content => text()();

  /// The font's key; see FontStore. Null for the app's own font.
  TextColumn get font => text().nullable()();

  /// In page points.
  RealColumn get fontSize => real()();

  /// 32-bit ARGB.
  IntColumn get color => integer()();

  /// The text's frame, in page points from the page's top left, before
  /// it's turned.
  RealColumn get x => real()();
  RealColumn get y => real()();
  RealColumn get width => real()();
  RealColumn get height => real()();

  /// How far it's turned clockwise about its middle, in radians.
  RealColumn get rotation => real().withDefault(const Constant(0.0))();

  /// Where a tap on it goes, as `PageLink` writes it; null if it's no link.
  TextColumn get link => text().nullable()();

  /// How it looks as a table, as `PageTable` writes it; null if it's none.
  TextColumn get tableLook => text().nullable()();

  /// How its letters and lines look, as `TextLook` writes it; null if plain.
  TextColumn get look => text().nullable()();

  /// When it was put on the page. Orders the text on a page: later ones
  /// lie on top.
  DateTimeColumn get addedAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Audio recorded in a notebook. The app keeps the file, named by the ID.
/// Deleting the notebook deletes this record; the repository deletes the
/// file.
@DataClassName('RecordingRow')
@TableIndex(name: 'recordings_by_notebook', columns: {#notebookId, #startedAt})
class Recordings extends Table {
  TextColumn get id => text()();
  TextColumn get notebookId =>
      text().references(Notebooks, #id, onDelete: KeyAction.cascade)();

  /// When recording began. Ink started t later was written t into the
  /// recording.
  DateTimeColumn get startedAt => dateTime()();

  /// Length in milliseconds. Null while recording, and after a recording
  /// was cut off until the app finishes it.
  IntColumn get durationMs => integer().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// The AI's summary of a notebook: the latest one made.
@DataClassName('SummaryRow')
class Summaries extends Table {
  TextColumn get notebookId =>
      text().references(Notebooks, #id, onDelete: KeyAction.cascade)();

  /// Its sections as JSON; see NotebookSummary.
  TextColumn get content => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {notebookId};
}

/// A flashcard of a notebook, made by the AI or the user, with when to
/// review it next.
@DataClassName('FlashcardRow')
@TableIndex(name: 'flashcards_by_notebook', columns: {#notebookId, #due})
class Flashcards extends Table {
  TextColumn get id => text()();
  TextColumn get notebookId =>
      text().references(Notebooks, #id, onDelete: KeyAction.cascade)();
  TextColumn get front => text()();
  TextColumn get back => text()();

  /// When it's next to be reviewed. New cards are due when made.
  DateTimeColumn get due => dateTime()();

  /// What the review scheduler knows of it, as JSON; null until its first
  /// review.
  TextColumn get schedule => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// The AI's latest quiz on a notebook.
@DataClassName('QuizRow')
class Quizzes extends Table {
  TextColumn get notebookId =>
      text().references(Notebooks, #id, onDelete: KeyAction.cascade)();

  /// Its questions as JSON; see Quiz.
  TextColumn get questions => text()();

  /// How many were answered right the last time it was taken; null if it
  /// hasn't been.
  IntColumn get lastScore => integer().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {notebookId};
}

/// App settings as key and JSON value pairs.
@DataClassName('SettingRow')
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// A sticker in the user's collection: ink and pictures to put on pages
/// again. Stickers belong to the app, not to a notebook.
@DataClassName('StickerRow')
class Stickers extends Table {
  TextColumn get id => text()();

  /// Its size in page points.
  RealColumn get width => real()();
  RealColumn get height => real()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// A stroke of ink in a sticker, with its points from the sticker's top
/// left. Deleting the sticker deletes it.
@DataClassName('StickerStrokeRow')
@TableIndex(name: 'sticker_strokes_by_sticker', columns: {#stickerId})
class StickerStrokes extends Table {
  TextColumn get id => text()();
  TextColumn get stickerId =>
      text().references(Stickers, #id, onDelete: KeyAction.cascade)();

  /// Orders the sticker's ink, drawn from 0 up.
  IntColumn get position => integer()();
  TextColumn get tool => textEnum<StrokeTool>()();

  /// 32-bit ARGB.
  IntColumn get color => integer()();
  RealColumn get width => real()();
  BlobColumn get points => blob().map(const StrokePointsConverter())();

  /// For tape, the name of the pattern printed on it.
  TextColumn get pattern => text().nullable()();

  /// For tape, how round its ends are: 0 cut square, 1 a half circle.
  RealColumn get roundEnds => real().withDefault(const Constant(0.0))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Typed text in a sticker, with its frame from the sticker's top left.
/// Deleting the sticker deletes it.
@DataClassName('StickerTextRow')
@TableIndex(name: 'sticker_texts_by_sticker', columns: {#stickerId})
class StickerTexts extends Table {
  TextColumn get id => text()();
  TextColumn get stickerId =>
      text().references(Stickers, #id, onDelete: KeyAction.cascade)();

  /// Orders the sticker's text, bottom first.
  IntColumn get position => integer()();
  TextColumn get content => text()();

  /// The font's key; see FontStore. Null for the app's own font.
  TextColumn get font => text().nullable()();
  RealColumn get fontSize => real()();

  /// 32-bit ARGB.
  IntColumn get color => integer()();
  RealColumn get x => real()();
  RealColumn get y => real()();
  RealColumn get width => real()();
  RealColumn get height => real()();

  /// How far it's turned clockwise about its middle, in radians.
  RealColumn get rotation => real().withDefault(const Constant(0.0))();

  /// Where a tap on it goes, as `PageLink` writes it; null if it's no link.
  TextColumn get link => text().nullable()();

  /// How it looks as a table, as `PageTable` writes it; null if it's none.
  TextColumn get tableLook => text().nullable()();

  /// How its letters and lines look, as `TextLook` writes it; null if plain.
  TextColumn get look => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// A picture in a sticker, with its frame from the sticker's top left. The
/// app keeps its file with the stickers', named by the ID. Deleting the
/// sticker deletes this record; the repository deletes the file.
@DataClassName('StickerImageRow')
@TableIndex(name: 'sticker_images_by_sticker', columns: {#stickerId})
class StickerImages extends Table {
  TextColumn get id => text()();
  TextColumn get stickerId =>
      text().references(Stickers, #id, onDelete: KeyAction.cascade)();

  /// Orders the sticker's pictures, bottom first.
  IntColumn get position => integer()();

  /// What the file was called, like `Screenshot.png`.
  TextColumn get name => text()();
  TextColumn get format => textEnum<ImageFormat>()();
  RealColumn get x => real()();
  RealColumn get y => real()();
  RealColumn get width => real()();
  RealColumn get height => real()();

  /// The part of the picture it shows; see ImageCrop.
  RealColumn get cropLeft => real().withDefault(const Constant(0.0))();
  RealColumn get cropTop => real().withDefault(const Constant(0.0))();
  RealColumn get cropRight => real().withDefault(const Constant(1.0))();
  RealColumn get cropBottom => real().withDefault(const Constant(1.0))();

  /// How far it's turned clockwise about its middle, in radians.
  RealColumn get rotation => real().withDefault(const Constant(0.0))();

  @override
  Set<Column> get primaryKey => {id};
}

/// A copy of a notebook as it was, saved now and then while it's edited,
/// to look back at and bring back. Kept on this device only. Not tied to
/// the notebook in the database, because bringing a version back replaces
/// the notebook; NotebookRepository deletes them with it.
@DataClassName('NotebookVersionRow')
@TableIndex(name: 'versions_by_notebook', columns: {#notebookId, #createdAt})
class NotebookVersions extends Table {
  TextColumn get id => text()();
  TextColumn get notebookId => text()();
  TextColumn get title => text()();
  IntColumn get pageCount => integer()();

  /// When the notebook was last changed before this copy was made.
  DateTimeColumn get notebookUpdatedAt => dateTime()();

  /// The notebook as notebook files hold it (see NotebookData), gzipped,
  /// without its pages if [pages] says where they are.
  BlobColumn get data => blob()();

  /// The IDs of its pages' copies in [VersionPages], in order, as a JSON
  /// list; null for a version from before those, with its pages in [data].
  TextColumn get pages => text().nullable()();

  /// The IDs of the PDFs, images and recordings it shows, as a JSON list,
  /// so they're kept while it is.
  TextColumn get files => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// A page as it was, for the versions that have it. A page that didn't
/// change from one version to the next is kept once for both; VersionCopies
/// deletes those no version has any more.
@DataClassName('VersionPageRow')
@TableIndex(name: 'version_pages_by_notebook', columns: {#notebookId, #pageId})
class VersionPages extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get notebookId => text()();
  TextColumn get pageId => text()();

  /// When the page was last changed before this copy was made: it has
  /// changed since if this is no longer the same.
  DateTimeColumn get pageUpdatedAt => dateTime()();

  /// The page as notebook files hold it (see NotebookData), gzipped.
  BlobColumn get data => blob()();
}

/// What can be undone and redone in a notebook, saved as it changes so
/// undo still works after the app is closed. Goes with its notebook, and
/// when the notebook is replaced, as bringing back a version does.
@DataClassName('UndoHistoryRow')
class UndoHistories extends Table {
  TextColumn get notebookId =>
      text().references(Notebooks, #id, onDelete: KeyAction.cascade)();

  /// The changes as JSON, gzipped (see UndoRepository).
  BlobColumn get data => blob()();

  /// The IDs of the images the changes can bring back, as a JSON list, so
  /// their files are kept.
  TextColumn get files => text()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {notebookId};
}

/// Notebooks in Recently deleted: hidden from the list, and deleted for
/// good after a while unless the user brings them back.
@DataClassName('BinnedNotebookRow')
class BinnedNotebooks extends Table {
  TextColumn get notebookId =>
      text().references(Notebooks, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get deletedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {notebookId};
}

/// Planner entries: classes, exams, due dates and the like.
@DataClassName('PlanItemRow')
@TableIndex(name: 'plan_items_by_start', columns: {#startsAt})
class PlanItems extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();

  /// A `PlanKind.id`: the built-in kinds' names, or a kind the user made.
  TextColumn get kind => text()();
  DateTimeColumn get startsAt => dateTime()();
  DateTimeColumn get endsAt => dateTime().nullable()();
  BoolColumn get allDay => boolean().withDefault(const Constant(false))();

  /// Whether it repeats at all. Kept for copies of the app from before
  /// [repeatRule], which read it as every week.
  BoolColumn get repeatsWeekly =>
      boolean().withDefault(const Constant(false))();

  /// When it repeats, as `Repeat.toJson` JSON; null for every week when
  /// [repeatsWeekly] is set, as before there were other choices.
  TextColumn get repeatRule => text().nullable()();

  /// Left empty when the notebook is deleted.
  TextColumn get notebookId => text().nullable().references(
    Notebooks,
    #id,
    onDelete: KeyAction.setNull,
  )();
  BoolColumn get done => boolean().withDefault(const Constant(false))();
  TextColumn get note => text().withDefault(const Constant(''))();

  /// Minutes before the start to remind; null for none.
  IntColumn get remindBefore => integer().nullable()();

  /// Whether the reminder is an alarm; null for no, as in entries and
  /// backups from before there were alarms.
  BoolColumn get alarm => boolean().nullable()();

  /// The `Subject.id` it's for, if any.
  TextColumn get subjectId => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// The words on each page, kept for search: PDF text, typed text and
/// handwriting. Read again once the page changes.
@DataClassName('PageWordsRow')
class PageWords extends Table {
  TextColumn get pageId =>
      text().references(Pages, #id, onDelete: KeyAction.cascade)();
  TextColumn get notebookId => text()();
  TextColumn get words => text()();

  /// The page's updatedAt when its words were read.
  DateTimeColumn get pageUpdatedAt => dateTime()();

  /// False if it has handwriting that couldn't be read yet, because its
  /// language wasn't on the phone.
  BoolColumn get handwritingRead => boolean()();

  /// The page's lines of handwriting and where each word is on it, as JSON:
  /// see `SearchRepository`. Null if they couldn't be read yet.
  TextColumn get handwriting => text().nullable()();

  @override
  Set<Column> get primaryKey => {pageId};
}

/// The words the device read on a page of a PDF that's only a picture, such
/// as a scan. Reading takes a while, so they're kept until the PDF goes.
/// Not in backups, as they can be read again.
@DataClassName('PdfScanWordsRow')
class PdfScanWords extends Table {
  TextColumn get pdfFileId =>
      text().references(PdfFiles, #id, onDelete: KeyAction.cascade)();

  /// Zero-based page number in that file.
  IntColumn get pageIndex => integer()();

  /// Empty if there's nothing to read on the page.
  TextColumn get words => text()();

  /// Where each of [words] is, in points, as JSON: see `PlacedWords`. Null
  /// if they were read before this was kept.
  TextColumn get places => text().nullable()();

  @override
  Set<Column> get primaryKey => {pdfFileId, pageIndex};
}

@DriftDatabase(
  tables: [
    Notebooks,
    PdfFiles,
    Pages,
    Strokes,
    ImageFiles,
    PageImages,
    PageTexts,
    Recordings,
    Settings,
    Stickers,
    StickerStrokes,
    StickerImages,
    StickerTexts,
    Summaries,
    Flashcards,
    Quizzes,
    NotebookVersions,
    VersionPages,
    UndoHistories,
    BinnedNotebooks,
    PlanItems,
    PageWords,
    PdfScanWords,
  ],
)
class AppDatabase extends _$AppDatabase {
  /// Opens the app's database file. Tests pass an in-memory [executor].
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'lockin_z'));

  /// What's true of tape among the strokes. The index of tape holds only
  /// these, and is used by queries that say exactly this.
  static const isTapeSql = "tool = 'tape'";

  /// Goes up by one with every change to the tables, with a step in
  /// [upgradeSteps] and its tables in `test/data/database/schema/`; see
  /// AGENTS.md.
  @override
  int get schemaVersion => 4;

  /// How to get to each version of the database from the one before it, by
  /// that version. A step stays as it is once the version is out, and names
  /// what it adds itself: the tables here are those of today.
  Map<int, UpgradeStep> get upgradeSteps => {
    // Links on pages.
    2: (db, _) async {
      await db._addTextColumn('page_texts', 'link');
      await db._addTextColumn('sticker_texts', 'link');
    },
    // Tables on pages.
    3: (db, _) async {
      await db._addTextColumn('page_texts', 'table_look');
      await db._addTextColumn('sticker_texts', 'table_look');
    },
    // Bold, lists, headings and the like.
    4: (db, _) async {
      await db._addTextColumn('page_texts', 'look');
      await db._addTextColumn('sticker_texts', 'look');
    },
  };

  /// Adds [column] to [table] for an upgrade step, unless it's there: a table
  /// [addWhatsMissing] just made has the columns of today.
  Future<void> _addTextColumn(String table, String column) async {
    final columns = await customSelect('PRAGMA table_info($table)').get();
    if (columns.any((row) => row.read<String>('name') == column)) return;
    await customStatement('ALTER TABLE $table ADD COLUMN $column TEXT');
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: SafeUpgrade(this).run,
    beforeOpen: (details) async {
      // SQLite ignores foreign keys unless each connection turns them on.
      await customStatement('PRAGMA foreign_keys = ON');
      // The timer widget's button opens the file too, while the app may
      // be open: then one waits a moment for the other to finish writing.
      await customStatement('PRAGMA busy_timeout = 5000');
      if (details.wasCreated) return;
      // Phones of testers have version 1 from before it was settled.
      if (schemaVersion == 1) await addWhatsMissing();
      await SafeUpgrade(this).forgetOldCopy();
    },
  );

  /// Adds what came to version 1 after testers had notebooks they want to
  /// keep. Only for that version: later changes are [upgradeSteps].
  Future<void> addWhatsMissing() async {
    final migrator = createMigrator();
    // Only makes the table if it's missing.
    await migrator.createTable(pageTexts);
    await migrator.createTable(stickerTexts);
    await migrator.createTable(summaries);
    await migrator.createTable(flashcards);
    await migrator.createTable(quizzes);
    await migrator.createTable(notebookVersions);
    await migrator.createTable(versionPages);
    await migrator.createTable(undoHistories);
    await migrator.createTable(binnedNotebooks);
    await migrator.createTable(planItems);
    await customStatement(
      'CREATE INDEX IF NOT EXISTS plan_items_by_start '
      'ON plan_items (starts_at)',
    );
    await migrator.createTable(pageWords);
    await migrator.createTable(pdfScanWords);
    await customStatement(
      'CREATE INDEX IF NOT EXISTS flashcards_by_notebook '
      'ON flashcards (notebook_id, due)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS versions_by_notebook '
      'ON notebook_versions (notebook_id, created_at)',
    );
    // Without these, finding a page's text or a sticker's parts reads
    // every row.
    for (final (name, table, columns) in const [
      ('page_texts_by_page', 'page_texts', 'page_id, added_at'),
      ('sticker_strokes_by_sticker', 'sticker_strokes', 'sticker_id'),
      ('sticker_texts_by_sticker', 'sticker_texts', 'sticker_id'),
      ('sticker_images_by_sticker', 'sticker_images', 'sticker_id'),
      ('pdf_files_by_notebook', 'pdf_files', 'notebook_id'),
      ('image_files_by_notebook', 'image_files', 'notebook_id'),
      ('version_pages_by_notebook', 'version_pages', 'notebook_id, page_id'),
    ]) {
      await customStatement(
        'CREATE INDEX IF NOT EXISTS $name ON $table ($columns)',
      );
    }

    /// Returns whether any were missing.
    Future<bool> addColumns(
      TableInfo<Table, Object?> table,
      List<GeneratedColumn<Object>> wanted,
    ) async {
      final columns = {
        for (final row in await customSelect(
          'PRAGMA table_info(${table.actualTableName})',
        ).get())
          row.read<String>('name'),
      };
      final missing = [
        for (final column in wanted)
          if (!columns.contains(column.name)) column,
      ];
      for (final column in missing) {
        await migrator.addColumn(table, column);
      }
      return missing.isNotEmpty;
    }

    await addColumns(pages, [
      pages.paperSpacing,
      pages.paperColor,
      pages.paperLineColor,
      pages.paperTemplate,
      pages.bookmark,
    ]);
    await addColumns(strokes, [strokes.pattern, strokes.roundEnds]);
    await addColumns(notebookVersions, [notebookVersions.pages]);
    if (await addColumns(pageWords, [pageWords.handwriting])) {
      // The next search reads the pages again, and where their words are.
      await delete(pageWords).go();
    }
    await addColumns(pdfScanWords, [pdfScanWords.places]);
    await customStatement(
      'CREATE INDEX IF NOT EXISTS strokes_tape ON strokes (page_id) '
      'WHERE $isTapeSql',
    );
    await addColumns(planItems, [
      planItems.repeatRule,
      planItems.subjectId,
      planItems.alarm,
    ]);
    await addColumns(stickerStrokes, [
      stickerStrokes.pattern,
      stickerStrokes.roundEnds,
    ]);
  }
}
