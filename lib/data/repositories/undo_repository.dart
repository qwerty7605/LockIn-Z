import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';

import '../../domain/models/page_change.dart';
import '../../domain/models/page_image.dart';
import '../../domain/models/page_text.dart';
import '../../domain/models/stroke.dart';
import '../database/app_database.dart';
import '../database/stroke_points_converter.dart';

/// What can be undone and redone, oldest first.
typedef SavedUndo = ({List<PageChange> undoable, List<PageChange> redoable});

/// Saves each notebook's undo and redo steps, so they still work after the
/// app is closed.
///
/// They're kept as gzipped JSON: `version`, then `undoable` and
/// `redoable`, lists of changes, each with `addedStrokes`,
/// `removedStrokes`, `addedImages`, `removedImages`, `addedTexts` and
/// `removedTexts`, left out when empty. Strokes' `points` are in the
/// database's format (see [StrokePointsConverter]), in base64.
class UndoRepository {
  UndoRepository(this._db, {DateTime Function()? clock})
    : _clock = clock ?? (() => DateTime.now().toUtc());

  /// The most steps of each kind saved; older ones are dropped.
  static const maxSteps = 100;

  static const _version = 1;
  static const _points = StrokePointsConverter();

  final AppDatabase _db;
  final DateTime Function() _clock;

  /// Notebook [notebookId]'s saved steps, without those on pages it no
  /// longer has. Null if there are none, or they can't be read.
  Future<SavedUndo?> load(String notebookId) async {
    final row = await (_db.select(
      _db.undoHistories,
    )..where((row) => row.notebookId.equals(notebookId))).getSingleOrNull();
    if (row == null) return null;
    final SavedUndo saved;
    try {
      final json = jsonDecode(utf8.decode(gzip.decode(row.data)));
      if (json is! Map<String, Object?> || json['version'] != _version) {
        return null;
      }
      saved = (
        undoable: _changes(json['undoable']),
        redoable: _changes(json['redoable']),
      );
    } on Object {
      // Damaged steps are only lost steps.
      return null;
    }
    final pageQuery = _db.selectOnly(_db.pages)
      ..addColumns([_db.pages.id])
      ..where(_db.pages.notebookId.equals(notebookId));
    final pages = {
      for (final page in await pageQuery.get()) page.read(_db.pages.id)!,
    };
    List<PageChange> onPages(List<PageChange> changes) => [
      for (final change in changes)
        if (_onlyOn(change, pages) case final kept when !kept.isEmpty) kept,
    ];
    return (
      undoable: onPages(saved.undoable),
      redoable: onPages(saved.redoable),
    );
  }

  /// Saves [undoable] and [redoable] steps for notebook [notebookId], the
  /// newest [maxSteps] of each.
  Future<void> save(
    String notebookId, {
    required List<PageChange> undoable,
    required List<PageChange> redoable,
  }) async {
    List<PageChange> newest(List<PageChange> changes) =>
        changes.length > maxSteps
        ? changes.sublist(changes.length - maxSteps)
        : changes;
    final kept = (undoable: newest(undoable), redoable: newest(redoable));
    if (kept.undoable.isEmpty && kept.redoable.isEmpty) {
      await (_db.delete(
        _db.undoHistories,
      )..where((row) => row.notebookId.equals(notebookId))).go();
      return;
    }
    final json = {
      'version': _version,
      'undoable': [for (final change in kept.undoable) _changeJson(change)],
      'redoable': [for (final change in kept.redoable) _changeJson(change)],
    };
    final files = {
      for (final change in [...kept.undoable, ...kept.redoable])
        for (final image in [...change.addedImages, ...change.removedImages])
          image.fileId,
    };
    // The notebook may be gone, deleted meanwhile.
    await _db.transaction(() async {
      final exists = await (_db.select(
        _db.notebooks,
      )..where((row) => row.id.equals(notebookId))).getSingleOrNull();
      if (exists == null) return;
      await _db
          .into(_db.undoHistories)
          .insertOnConflictUpdate(
            UndoHistoryRow(
              notebookId: notebookId,
              data: Uint8List.fromList(
                gzip.encode(utf8.encode(jsonEncode(json))),
              ),
              files: jsonEncode(files.toList()),
              updatedAt: _clock(),
            ),
          );
    });
  }

  static PageChange _onlyOn(PageChange change, Set<String> pages) => PageChange(
    addedStrokes: [
      for (final stroke in change.addedStrokes)
        if (pages.contains(stroke.pageId)) stroke,
    ],
    removedStrokes: [
      for (final stroke in change.removedStrokes)
        if (pages.contains(stroke.pageId)) stroke,
    ],
    addedImages: [
      for (final image in change.addedImages)
        if (pages.contains(image.pageId)) image,
    ],
    removedImages: [
      for (final image in change.removedImages)
        if (pages.contains(image.pageId)) image,
    ],
    addedTexts: [
      for (final text in change.addedTexts)
        if (pages.contains(text.pageId)) text,
    ],
    removedTexts: [
      for (final text in change.removedTexts)
        if (pages.contains(text.pageId)) text,
    ],
  );

  static Map<String, Object?> _changeJson(PageChange change) => {
    if (change.addedStrokes.isNotEmpty)
      'addedStrokes': change.addedStrokes.map(_strokeJson).toList(),
    if (change.removedStrokes.isNotEmpty)
      'removedStrokes': change.removedStrokes.map(_strokeJson).toList(),
    if (change.addedImages.isNotEmpty)
      'addedImages': change.addedImages.map(_imageJson).toList(),
    if (change.removedImages.isNotEmpty)
      'removedImages': change.removedImages.map(_imageJson).toList(),
    if (change.addedTexts.isNotEmpty)
      'addedTexts': change.addedTexts.map(_textJson).toList(),
    if (change.removedTexts.isNotEmpty)
      'removedTexts': change.removedTexts.map(_textJson).toList(),
  };

  static List<PageChange> _changes(Object? json) => [
    for (final change in json! as List<Object?>)
      _change(change! as Map<String, Object?>),
  ];

  static PageChange _change(Map<String, Object?> json) {
    List<T> list<T>(String key, T Function(Map<String, Object?>) read) => [
      for (final item in (json[key] as List<Object?>?) ?? const [])
        read(item! as Map<String, Object?>),
    ];
    return PageChange(
      addedStrokes: list('addedStrokes', _stroke),
      removedStrokes: list('removedStrokes', _stroke),
      addedImages: list('addedImages', _image),
      removedImages: list('removedImages', _image),
      addedTexts: list('addedTexts', _text),
      removedTexts: list('removedTexts', _text),
    );
  }

  static Map<String, Object?> _strokeJson(Stroke stroke) => {
    'id': stroke.id,
    'pageId': stroke.pageId,
    'tool': stroke.tool.name,
    'color': stroke.color,
    'width': stroke.width,
    'points': base64.encode(_points.toSql(stroke.points)),
    'startedAt': stroke.startedAt.toUtc().toIso8601String(),
    'pattern': ?stroke.pattern,
    if (stroke.roundEnds > 0) 'roundEnds': stroke.roundEnds,
  };

  static Stroke _stroke(Map<String, Object?> json) => Stroke(
    id: json['id']! as String,
    pageId: json['pageId']! as String,
    tool: StrokeTool.values.byName(json['tool']! as String),
    color: json['color']! as int,
    width: (json['width']! as num).toDouble(),
    points: _points.fromSql(base64.decode(json['points']! as String)),
    startedAt: DateTime.parse(json['startedAt']! as String).toUtc(),
    pattern: json['pattern'] as String?,
    roundEnds: (json['roundEnds'] as num?)?.toDouble() ?? 0,
  );

  static Map<String, Object?> _imageJson(PageImage image) => {
    'id': image.id,
    'pageId': image.pageId,
    'fileId': image.fileId,
    'x': image.x,
    'y': image.y,
    'width': image.width,
    'height': image.height,
    'crop': [
      image.crop.left,
      image.crop.top,
      image.crop.right,
      image.crop.bottom,
    ],
    'rotation': image.rotation,
    'addedAt': image.addedAt.toUtc().toIso8601String(),
  };

  static PageImage _image(Map<String, Object?> json) {
    final crop = [
      for (final side in json['crop']! as List<Object?>)
        (side! as num).toDouble(),
    ];
    return PageImage(
      id: json['id']! as String,
      pageId: json['pageId']! as String,
      fileId: json['fileId']! as String,
      x: (json['x']! as num).toDouble(),
      y: (json['y']! as num).toDouble(),
      width: (json['width']! as num).toDouble(),
      height: (json['height']! as num).toDouble(),
      crop: ImageCrop(crop[0], crop[1], crop[2], crop[3]),
      rotation: (json['rotation']! as num).toDouble(),
      addedAt: DateTime.parse(json['addedAt']! as String).toUtc(),
    );
  }

  static Map<String, Object?> _textJson(PageText text) => {
    'id': text.id,
    'pageId': text.pageId,
    'content': text.content,
    'font': ?text.font,
    'fontSize': text.fontSize,
    'color': text.color,
    'x': text.x,
    'y': text.y,
    'width': text.width,
    'height': text.height,
    'rotation': text.rotation,
    'addedAt': text.addedAt.toUtc().toIso8601String(),
  };

  static PageText _text(Map<String, Object?> json) => PageText(
    id: json['id']! as String,
    pageId: json['pageId']! as String,
    content: json['content']! as String,
    font: json['font'] as String?,
    fontSize: (json['fontSize']! as num).toDouble(),
    color: json['color']! as int,
    x: (json['x']! as num).toDouble(),
    y: (json['y']! as num).toDouble(),
    width: (json['width']! as num).toDouble(),
    height: (json['height']! as num).toDouble(),
    rotation: (json['rotation']! as num).toDouble(),
    addedAt: DateTime.parse(json['addedAt']! as String).toUtc(),
  );
}
