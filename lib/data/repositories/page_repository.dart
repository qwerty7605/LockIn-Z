import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/models/notebook_page.dart';
import '../../domain/models/notebook_text.dart';
import '../../domain/models/outside_values.dart';
import '../../domain/models/page_change.dart';
import '../../domain/models/page_image.dart';
import '../../domain/models/page_link.dart';
import '../../domain/models/page_table.dart';
import '../../domain/models/text_look.dart';
import '../../domain/models/page_text.dart';
import '../../domain/models/stroke.dart';
import '../database/app_database.dart';

/// Reads and writes pages and the ink, images and text on them.
class PageRepository {
  PageRepository(this._db, {DateTime Function()? clock})
    : _clock = clock ?? (() => DateTime.now().toUtc());

  final AppDatabase _db;
  final DateTime Function() _clock;

  /// The notebook's pages, in order.
  Future<List<NotebookPage>> getPages(String notebookId) async {
    final query = _db.select(_db.pages)
      ..where((p) => p.notebookId.equals(notebookId))
      ..orderBy([(p) => OrderingTerm.asc(p.position)]);
    return [for (final row in await query.get()) _pageFrom(row)];
  }

  static NotebookPage _pageFrom(PageRow row) {
    final (:width, :height) = safePageSize(row.width, row.height);
    return NotebookPage(
      id: row.id,
      notebookId: row.notebookId,
      position: row.position,
      paper: PagePaper(
        style: row.paper,
        spacing: row.paperSpacing,
        color: row.paperColor ?? PagePaper.white,
        lineColor: row.paperLineColor,
        template: templateFromSql(row.paperTemplate),
      ),
      width: width,
      height: height,
      pdf: switch ((row.pdfFileId, row.pdfPageIndex)) {
        (final fileId?, final index?) => PdfPageRef(
          fileId: fileId,
          index: index,
        ),
        _ => null,
      },
      bookmark: row.bookmark,
    );
  }

  /// Adds [page] at its position, moving the pages from there on down one,
  /// with [content] on it, if there's any: both are saved, or neither.
  Future<void> insertPage(NotebookPage page, {PageChange? content}) async {
    final now = _clock();
    await _db.transaction(() async {
      await (_db.update(_db.pages)..where(
            (p) =>
                p.notebookId.equals(page.notebookId) &
                p.position.isBiggerOrEqualValue(page.position),
          ))
          .write(
            PagesCompanion.custom(
              position: _db.pages.position + const Constant(1),
            ),
          );
      await _db
          .into(_db.pages)
          .insert(
            PageRow(
              id: page.id,
              notebookId: page.notebookId,
              position: page.position,
              paper: page.paper.style,
              paperSpacing: page.paper.spacing,
              paperColor: _savedColor(page.paper),
              paperLineColor: page.paper.lineColor,
              paperTemplate: templateToSql(page.paper.template),
              width: page.width,
              height: page.height,
              pdfFileId: page.pdf?.fileId,
              pdfPageIndex: page.pdf?.index,
              bookmark: page.bookmark,
              createdAt: now,
              updatedAt: now,
            ),
          );
      if (content != null) await applyChange(content);
      await _touchNotebook(page.notebookId, now);
    });
  }

  /// The pages of notebook [notebookId] to link to, in order: their IDs, and
  /// the names of those bookmarked.
  Future<List<({String id, String? bookmark})>> pagesToLink(
    String notebookId,
  ) async {
    final query = _db.select(_db.pages)
      ..where((page) => page.notebookId.equals(notebookId))
      ..orderBy([(page) => OrderingTerm.asc(page.position)]);
    return [
      for (final page in await query.get())
        (id: page.id, bookmark: page.bookmark),
    ];
  }

  /// Where [link] leads now: the notebook, and the page's place in it. Null
  /// if it's gone or in Recently deleted.
  Future<({String notebookId, int index})?> placeOf(PageLink link) async {
    final row = await _db
        .customSelect(
          link.pageId == null
              ? 'SELECT id AS notebook, 0 AS position FROM notebooks '
                    'WHERE id = ?1 AND id NOT IN '
                    '(SELECT notebook_id FROM binned_notebooks)'
              : 'SELECT notebook_id AS notebook, position FROM pages '
                    'WHERE id = ?1 AND notebook_id NOT IN '
                    '(SELECT notebook_id FROM binned_notebooks)',
          variables: [Variable(link.pageId ?? link.notebookId)],
        )
        .getSingleOrNull();
    return row == null
        ? null
        : (
            notebookId: row.read<String>('notebook'),
            index: row.read<int>('position'),
          );
  }

  /// Deletes the page with [pageId] and its ink, moving the pages after it
  /// up one.
  Future<void> deletePage(String pageId) async {
    final now = _clock();
    await _db.transaction(() async {
      final page = await (_db.select(
        _db.pages,
      )..where((p) => p.id.equals(pageId))).getSingleOrNull();
      if (page == null) return;
      await (_db.delete(_db.pages)..where((p) => p.id.equals(pageId))).go();
      await (_db.update(_db.pages)..where(
            (p) =>
                p.notebookId.equals(page.notebookId) &
                p.position.isBiggerThanValue(page.position),
          ))
          .write(
            PagesCompanion.custom(
              position: _db.pages.position - const Constant(1),
            ),
          );
      await _touchNotebook(page.notebookId, now);
    });
  }

  /// Puts the pages of [notebookId] in the order of [pageIds], which holds
  /// all of them.
  Future<void> reorderPages(String notebookId, List<String> pageIds) async {
    final now = _clock();
    await _db.transaction(() async {
      // Out of the way first, as two pages can't share a position.
      await (_db.update(
        _db.pages,
      )..where((p) => p.notebookId.equals(notebookId))).write(
        PagesCompanion.custom(
          position: -_db.pages.position - const Constant(1),
        ),
      );
      for (final (index, id) in pageIds.indexed) {
        await (_db.update(_db.pages)..where((p) => p.id.equals(id))).write(
          PagesCompanion(position: Value(index)),
        );
      }
      await _touchNotebook(notebookId, now);
    });
  }

  /// [template] as saved; null for none.
  static String? templateToSql(PlannerTemplate? template) =>
      template == null ? null : jsonEncode(template.toJson());

  /// A saved template; null for none, or one that can't be read.
  static PlannerTemplate? templateFromSql(String? json) {
    if (json == null) return null;
    try {
      return PlannerTemplate.fromJson(safeJson(jsonDecode(json)));
    } on FormatException {
      return null;
    }
  }

  /// The color to save for [paper]: null if it's white.
  static int? _savedColor(PagePaper paper) =>
      paper.color == PagePaper.white ? null : paper.color;

  /// Changes the paper of the pages with [pageIds].
  Future<void> setPaper(Set<String> pageIds, PagePaper paper) async {
    final now = _clock();
    await _db.transaction(() async {
      await (_db.update(_db.pages)..where((p) => p.id.isIn(pageIds))).write(
        PagesCompanion(
          paper: Value(paper.style),
          paperSpacing: Value(paper.spacing),
          paperColor: Value(_savedColor(paper)),
          paperLineColor: Value(paper.lineColor),
          updatedAt: Value(now),
        ),
      );
      await _touchNotebooksOf(pageIds, now);
    });
  }

  /// Changes what's printed on planner pages: [templates] by page ID.
  Future<void> setTemplates(Map<String, PlannerTemplate> templates) async {
    if (templates.isEmpty) return;
    final now = _clock();
    await _db.transaction(() async {
      for (final MapEntry(key: id, value: template) in templates.entries) {
        await (_db.update(_db.pages)..where((p) => p.id.equals(id))).write(
          PagesCompanion(
            paperTemplate: Value(templateToSql(template)),
            updatedAt: Value(now),
          ),
        );
      }
      await _touchNotebooksOf(templates.keys.toSet(), now);
    });
  }

  /// Bookmarks the page with [pageId] as [name], empty for none, or takes
  /// its bookmark away when [name] is null.
  Future<void> setBookmark(String pageId, String? name) async {
    final now = _clock();
    await _db.transaction(() async {
      await (_db.update(_db.pages)..where((p) => p.id.equals(pageId))).write(
        PagesCompanion(bookmark: Value(name), updatedAt: Value(now)),
      );
      await _touchNotebooksOf({pageId}, now);
    });
  }

  /// The page's strokes, in the order they were drawn. They're read some at
  /// a time, so the screen keeps moving meanwhile: a full page has over a
  /// thousand.
  Future<List<Stroke>> getStrokes(String pageId) async {
    final query = _db.select(_db.strokes)
      ..where((s) => s.pageId.equals(pageId))
      ..orderBy([
        (s) => OrderingTerm.asc(s.startedAt),
        (s) => OrderingTerm.asc(s.id),
      ]);
    final strokes = <Stroke>[];
    while (true) {
      final rows = await (query..limit(strokesAtOnce, offset: strokes.length))
          .get();
      strokes.addAll(rows.map(_toStroke));
      if (rows.length < strokesAtOnce) return strokes;
    }
  }

  /// How many strokes are read at a time.
  static const strokesAtOnce = 200;

  /// The page's images, bottom first.
  Future<List<PageImage>> getImages(String pageId) async {
    final query = _db.select(_db.pageImages)
      ..where((i) => i.pageId.equals(pageId))
      ..orderBy([
        (i) => OrderingTerm.asc(i.addedAt),
        (i) => OrderingTerm.asc(i.id),
      ]);
    return [for (final row in await query.get()) _toImage(row)];
  }

  /// The page's text, bottom first.
  Future<List<PageText>> getTexts(String pageId) async {
    final query = _db.select(_db.pageTexts)
      ..where((t) => t.pageId.equals(pageId))
      ..orderBy([
        (t) => OrderingTerm.asc(t.addedAt),
        (t) => OrderingTerm.asc(t.id),
      ]);
    return [for (final row in await query.get()) _toText(row)];
  }

  /// The text of all the notebook's pages, by page ID, bottom first.
  Future<Map<String, List<PageText>>> getTextsByPage(String notebookId) async {
    final query =
        _db.select(_db.pageTexts).join([
            innerJoin(
              _db.pages,
              _db.pages.id.equalsExp(_db.pageTexts.pageId),
              useColumns: false,
            ),
          ])
          ..where(_db.pages.notebookId.equals(notebookId))
          ..orderBy([
            OrderingTerm.asc(_db.pageTexts.addedAt),
            OrderingTerm.asc(_db.pageTexts.id),
          ]);
    final texts = <String, List<PageText>>{};
    for (final row in await query.get()) {
      final text = _toText(row.readTable(_db.pageTexts));
      (texts[text.pageId] ??= []).add(text);
    }
    return texts;
  }

  /// All that's on the page.
  Future<PageContent> getContent(String pageId) async => (
    strokes: await getStrokes(pageId),
    images: await getImages(pageId),
    texts: await getTexts(pageId),
  );

  /// How many strokes there are on each of the notebook's pages, and how many
  /// pictures that take up a quarter of it or more, such as photos of
  /// handouts, by page ID, without reading any.
  Future<Map<String, ({int strokes, int photos})>> countInk(
    String notebookId,
  ) async {
    final rows = await _db
        .customSelect(
          'SELECT p.id, '
          '(SELECT COUNT(*) FROM strokes s WHERE s.page_id = p.id) '
          'AS strokes, '
          '(SELECT COUNT(*) FROM page_images i WHERE i.page_id = p.id '
          'AND i.width * i.height * 4 >= p.width * p.height) AS photos '
          'FROM pages p WHERE p.notebook_id = ?1',
          variables: [Variable.withString(notebookId)],
          readsFrom: {_db.pages, _db.strokes, _db.pageImages},
        )
        .get();
    return {
      for (final row in rows)
        row.read<String>('id'): (
          strokes: row.read<int>('strokes'),
          photos: row.read<int>('photos'),
        ),
    };
  }

  /// Whether anything on the notebook's pages was drawn with one of [tools],
  /// without reading it.
  Future<bool> hasStrokesOf(String notebookId, Set<StrokeTool> tools) async {
    final query = _db.selectOnly(_db.strokes)
      ..addColumns([_db.strokes.id])
      ..where(
        _db.strokes.pageId.isInQuery(_pageIdsOf(notebookId)) &
            _db.strokes.tool.isInValues(tools),
      )
      ..limit(1);
    return await query.getSingleOrNull() != null;
  }

  /// The notebook's pages, or those of [range], in order, each with what's on
  /// it. They're read one by one, as all of a big notebook's at once would
  /// fill the memory.
  Stream<(NotebookPage, PageContent)> readNotebook(
    String notebookId, {
    PageRange? range,
  }) async* {
    for (final page in await getPages(notebookId)) {
      if (range != null && !range.has(page.position + 1)) continue;
      yield (page, await getContent(page.id));
    }
  }

  /// The IDs of the tape on the notebook's pages, by page ID, without
  /// reading the rest of what's on them.
  Future<Map<String, Set<String>>> getTape(String notebookId) async {
    final query = _db.selectOnly(_db.strokes)
      ..addColumns([_db.strokes.pageId, _db.strokes.id])
      ..where(
        // Written out rather than passed in, so the index of tape is used.
        const CustomExpression<bool>(AppDatabase.isTapeSql) &
            _db.strokes.pageId.isInQuery(_pageIdsOf(notebookId)),
      );
    final tape = <String, Set<String>>{};
    for (final row in await query.get()) {
      final pageId = row.read(_db.strokes.pageId)!;
      (tape[pageId] ??= {}).add(row.read(_db.strokes.id)!);
    }
    return tape;
  }

  /// The keys of the fonts the text on the notebook's pages is in, apart
  /// from the app's own.
  Future<Set<String>> getFonts(String notebookId) async {
    final query = _db.selectOnly(_db.pageTexts, distinct: true)
      ..addColumns([_db.pageTexts.font])
      ..where(
        _db.pageTexts.font.isNotNull() &
            _db.pageTexts.pageId.isInQuery(_pageIdsOf(notebookId)),
      );
    return {for (final row in await query.get()) row.read(_db.pageTexts.font)!};
  }

  BaseSelectStatement _pageIdsOf(String notebookId) => _db.selectOnly(_db.pages)
    ..addColumns([_db.pages.id])
    ..where(_db.pages.notebookId.equals(notebookId));

  /// Saves [change] in one transaction, and marks the pages and notebooks it
  /// touches as edited. The files of the images it adds must be kept
  /// already; see ImageRepository.
  Future<void> applyChange(PageChange change) async {
    if (change.isEmpty) return;
    final now = _clock();
    final pageIds = {
      for (final stroke in [...change.removedStrokes, ...change.addedStrokes])
        stroke.pageId,
      for (final image in [...change.removedImages, ...change.addedImages])
        image.pageId,
      for (final text in [...change.removedTexts, ...change.addedTexts])
        text.pageId,
    };
    await _db.transaction(() async {
      if (change.removedStrokes.isNotEmpty) {
        final ids = [for (final stroke in change.removedStrokes) stroke.id];
        await (_db.delete(_db.strokes)..where((s) => s.id.isIn(ids))).go();
      }
      if (change.removedImages.isNotEmpty) {
        final ids = [for (final image in change.removedImages) image.id];
        await (_db.delete(_db.pageImages)..where((i) => i.id.isIn(ids))).go();
      }
      if (change.removedTexts.isNotEmpty) {
        final ids = [for (final text in change.removedTexts) text.id];
        await (_db.delete(_db.pageTexts)..where((t) => t.id.isIn(ids))).go();
      }
      if (change.addedStrokes.isNotEmpty ||
          change.addedImages.isNotEmpty ||
          change.addedTexts.isNotEmpty) {
        await _db.batch((batch) {
          batch
            ..insertAll(_db.strokes, [
              for (final stroke in change.addedStrokes) _toRow(stroke, now),
            ], mode: InsertMode.insertOrReplace)
            ..insertAll(_db.pageImages, [
              for (final image in change.addedImages) _toImageRow(image, now),
            ], mode: InsertMode.insertOrReplace)
            ..insertAll(_db.pageTexts, [
              for (final text in change.addedTexts) _toTextRow(text, now),
            ], mode: InsertMode.insertOrReplace);
        });
      }
      await (_db.update(_db.pages)..where((p) => p.id.isIn(pageIds))).write(
        PagesCompanion(updatedAt: Value(now)),
      );
      await _touchNotebooksOf(pageIds, now);
    });
  }

  Future<void> _touchNotebook(String notebookId, DateTime now) =>
      (_db.update(_db.notebooks)..where((n) => n.id.equals(notebookId))).write(
        NotebooksCompanion(updatedAt: Value(now)),
      );

  /// Marks the notebooks holding [pageIds] as edited at [now].
  Future<void> _touchNotebooksOf(Set<String> pageIds, DateTime now) async {
    final notebookIds = _db.selectOnly(_db.pages)
      ..addColumns([_db.pages.notebookId])
      ..where(_db.pages.id.isIn(pageIds));
    await (_db.update(_db.notebooks)..where((n) => n.id.isInQuery(notebookIds)))
        .write(NotebooksCompanion(updatedAt: Value(now)));
  }

  Stroke _toStroke(StrokeRow row) => Stroke(
    id: row.id,
    pageId: row.pageId,
    tool: row.tool,
    color: row.color,
    width: row.width,
    points: row.points,
    startedAt: row.startedAt,
    pattern: row.pattern,
    roundEnds: row.roundEnds,
  );

  StrokeRow _toRow(Stroke stroke, DateTime now) => StrokeRow(
    id: stroke.id,
    pageId: stroke.pageId,
    tool: stroke.tool,
    color: stroke.color,
    width: stroke.width,
    points: stroke.points,
    pattern: stroke.pattern,
    roundEnds: stroke.roundEnds,
    startedAt: stroke.startedAt,
    createdAt: now,
    updatedAt: now,
  );

  PageText _toText(PageTextRow row) => PageText(
    id: row.id,
    pageId: row.pageId,
    content: row.content,
    font: row.font,
    fontSize: row.fontSize,
    color: row.color,
    x: row.x,
    y: row.y,
    width: row.width,
    height: row.height,
    rotation: row.rotation,
    link: PageLink.parse(row.link),
    table: PageTable.parse(row.tableLook),
    look: TextLook.parse(row.look),
    addedAt: row.addedAt,
  );

  PageTextRow _toTextRow(PageText text, DateTime now) => PageTextRow(
    id: text.id,
    pageId: text.pageId,
    content: text.content,
    font: text.font,
    fontSize: text.fontSize,
    color: text.color,
    x: text.x,
    y: text.y,
    width: text.width,
    height: text.height,
    rotation: text.rotation,
    link: text.link?.toString(),
    tableLook: text.table?.toString(),
    look: text.look?.toString(),
    addedAt: text.addedAt,
    createdAt: now,
    updatedAt: now,
  );

  PageImage _toImage(PageImageRow row) => PageImage(
    id: row.id,
    pageId: row.pageId,
    fileId: row.imageFileId,
    x: row.x,
    y: row.y,
    width: row.width,
    height: row.height,
    crop: ImageCrop(row.cropLeft, row.cropTop, row.cropRight, row.cropBottom),
    rotation: row.rotation,
    addedAt: row.addedAt,
  );

  PageImageRow _toImageRow(PageImage image, DateTime now) => PageImageRow(
    id: image.id,
    pageId: image.pageId,
    imageFileId: image.fileId,
    x: image.x,
    y: image.y,
    width: image.width,
    height: image.height,
    cropLeft: image.crop.left,
    cropTop: image.crop.top,
    cropRight: image.crop.right,
    cropBottom: image.crop.bottom,
    rotation: image.rotation,
    addedAt: image.addedAt,
    createdAt: now,
    updatedAt: now,
  );
}

/// What's on a page: its ink, images and typed text, each bottom first.
typedef PageContent = ({
  List<Stroke> strokes,
  List<PageImage> images,
  List<PageText> texts,
});
