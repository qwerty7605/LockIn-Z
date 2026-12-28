import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/outside_text.dart';
import '../../domain/models/page_change.dart';
import '../../domain/models/page_design.dart';
import '../../domain/models/page_image.dart';
import '../../domain/models/page_paper.dart';
import '../../domain/models/page_text.dart';
import '../../domain/models/stroke.dart';
import '../database/app_database.dart';
import '../services/page_content_json.dart';
import '../services/picture_bytes.dart';
import 'image_repository.dart';
import 'page_repository.dart';

/// Keeps the pages the user saved as designs, in the settings table: the
/// list of them under [listKey], and what's on each, with its pictures'
/// files in base64, under [contentKey].
class PageDesignRepository {
  PageDesignRepository(
    this._db, {
    this._uuid = const Uuid(),
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  static const listKey = 'page_designs';
  static String contentKey(String id) => 'page_design.$id';

  final AppDatabase _db;
  final Uuid _uuid;
  final DateTime Function() _clock;

  /// The designs, oldest first.
  Stream<List<PageDesign>> watchDesigns() =>
      (_db.select(_db.settings)..where((row) => row.key.equals(listKey)))
          .watchSingleOrNull()
          .map((row) => _listFrom(row?.value));

  Future<List<PageDesign>> designs() async => _listFrom(await _read(listKey));

  /// Saves a page with [paper] and of [width] by [height] as a design called
  /// [name], with what's on it and its pictures' [files]. Returns null if
  /// there are [PageDesign.most] designs already.
  Future<PageDesign?> save({
    required String name,
    required PagePaper paper,
    required double width,
    required double height,
    List<Stroke> strokes = const [],
    List<PageText> texts = const [],
    List<PageImage> images = const [],
    Map<String, DesignFile> files = const {},
  }) => _db.transaction(() async {
    final designs = await this.designs();
    if (designs.length >= PageDesign.most) return null;
    final design = PageDesign(
      id: _uuid.v7(),
      name: cleanName(name),
      paper: paper.withoutTemplate,
      width: width,
      height: height,
      savedAt: _clock(),
    );
    await _write(contentKey(design.id), {
      'strokes': strokes.map(strokeToJson).toList(),
      'texts': texts.map(pageTextToJson).toList(),
      'images': images.map(pageImageToJson).toList(),
      'files': {
        for (final image in images)
          if (files[image.fileId] case final file?)
            image.fileId: {
              'name': file.name,
              'bytes': base64Encode(file.bytes),
            },
      },
    });
    await _writeList([...designs, design]);
    return design;
  });

  /// What's on design [id]; nothing if it's gone or can't be read.
  Future<PageDesignContent> content(String id) async {
    final json = await _read(contentKey(id));
    if (json is! Map<String, Object?>) return const PageDesignContent();
    try {
      List<T> list<T>(String key, T Function(Map<String, Object?>) read) => [
        for (final item in (json[key] as List<Object?>?) ?? const [])
          read(item! as Map<String, Object?>),
      ];
      final images = list('images', pageImageFromJson);
      final files = <String, DesignFile>{
        if (json['files'] case final Map<String, Object?> files)
          for (final MapEntry(:key, :value) in files.entries)
            if (value case {
              'name': final String name,
              'bytes': final String bytes,
            })
              key: (name: name, bytes: base64Decode(bytes)),
      };
      return PageDesignContent(
        strokes: list('strokes', strokeFromJson),
        texts: list('texts', pageTextFromJson),
        // A picture without its file can't be shown.
        images: [
          for (final image in images)
            if (files.containsKey(image.fileId)) image,
        ],
        files: files,
      );
    } on Object {
      return const PageDesignContent();
    }
  }

  /// What's on [design], made new for page [pageId] of notebook
  /// [notebookId]: its pictures' files are kept for the notebook, through
  /// [images], once for each design.
  Future<PageChange> contentFor(
    PageDesign design, {
    required String notebookId,
    required String pageId,
    required ImageRepository images,
  }) async {
    final content = await this.content(design.id);
    final fileIds = <String, String>{};
    for (final MapEntry(key: fileId, value: file) in content.files.entries) {
      final kept = await images.importBytes(
        notebookId,
        Uint8List.fromList(file.bytes),
        name: file.name,
        sourceId: 'design/${design.id}/$fileId',
      );
      fileIds[fileId] = kept.id;
    }
    final now = _clock();
    return PageChange(
      addedStrokes: [
        for (final stroke in content.strokes)
          Stroke(
            id: _uuid.v7(),
            pageId: pageId,
            tool: stroke.tool,
            color: stroke.color,
            width: stroke.width,
            points: stroke.points,
            startedAt: now,
            pattern: stroke.pattern,
            roundEnds: stroke.roundEnds,
          ),
      ],
      addedTexts: [
        for (final text in content.texts)
          PageText(
            id: _uuid.v7(),
            pageId: pageId,
            content: text.content,
            font: text.font,
            fontSize: text.fontSize,
            color: text.color,
            x: text.x,
            y: text.y,
            width: text.width,
            height: text.height,
            rotation: text.rotation,
            link: text.link,
            table: text.table,
            look: text.look,
            addedAt: now,
          ),
      ],
      addedImages: [
        for (final image in content.images)
          if (fileIds[image.fileId] case final fileId?)
            PageImage(
              id: _uuid.v7(),
              pageId: pageId,
              fileId: fileId,
              x: image.x,
              y: image.y,
              width: image.width,
              height: image.height,
              crop: image.crop,
              rotation: image.rotation,
              addedAt: now,
            ),
      ],
    );
  }

  /// Puts what's on [design] on the first page of notebook [notebookId],
  /// one just made from it.
  Future<void> fillFirstPage(
    String notebookId,
    PageDesign design, {
    required ImageRepository images,
  }) async {
    final first =
        await (_db.select(_db.pages)
              ..where((page) => page.notebookId.equals(notebookId))
              ..orderBy([(page) => OrderingTerm.asc(page.position)])
              ..limit(1))
            .getSingleOrNull();
    if (first == null) return;
    final change = await contentFor(
      design,
      notebookId: notebookId,
      pageId: first.id,
      images: images,
    );
    await PageRepository(_db).applyChange(change);
  }

  Future<void> rename(String id, String name) => _db.transaction(() async {
    await _writeList([
      for (final design in await designs())
        design.id == id ? design.renamed(cleanName(name)) : design,
    ]);
  });

  Future<void> delete(String id) => _db.transaction(() async {
    await _writeList([
      for (final design in await designs())
        if (design.id != id) design,
    ]);
    await (_db.delete(
      _db.settings,
    )..where((row) => row.key.equals(contentKey(id)))).go();
  });

  /// The designs and what's on them, for backups.
  Future<Map<String, Object?>> toJson() async {
    final designs = await this.designs();
    return {
      'designs': designs.map((design) => design.toJson()).toList(),
      'content': {
        for (final design in designs)
          design.id: await _read(contentKey(design.id)),
      },
    };
  }

  /// Adds the designs in a backup's [json], made by [toJson], that aren't
  /// here. Those here stay as they are.
  Future<void> restore(Object? json) => _db.transaction(() async {
    if (json is! Map<String, Object?>) return;
    final here = await designs();
    final ids = {for (final design in here) design.id};
    final content = json['content'];
    if (content is! Map<String, Object?>) return;
    final added = [
      for (final design in _listFrom(json['designs']))
        if (!ids.contains(design.id) &&
            content[design.id] is Map<String, Object?>)
          design,
    ];
    final kept = added.take(PageDesign.most - here.length).toList();
    for (final design in kept) {
      await _write(
        contentKey(design.id),
        _withSafePictures(content[design.id]! as Map<String, Object?>),
      );
    }
    if (kept.isNotEmpty) await _writeList([...here, ...kept]);
  });

  /// What's on a design in a backup, without pictures' files that aren't as
  /// the app keeps them. The list of designs shows them all.
  static Map<String, Object?> _withSafePictures(
    Map<String, Object?> content,
  ) => {
    ...content,
    if (content['files'] case final Map<String, Object?> files)
      'files': {
        for (final MapEntry(:key, :value) in files.entries)
          if (value case {'bytes': final String bytes} when _isPicture(bytes))
            key: value,
      },
  };

  static bool _isPicture(String base64) {
    try {
      final header = headerOf(base64Decode(base64));
      return header != null && isOpenable(header);
    } on FormatException {
      return false;
    }
  }

  /// [name] trimmed and cut to [PageDesign.longestName], or "Design" if
  /// blank.
  static String cleanName(String name) {
    final trimmed = name.trim();
    return trimmed.isEmpty
        ? 'Design'
        : firstPart(trimmed, PageDesign.longestName).trimRight();
  }

  Future<Object?> _read(String key) async {
    final row = await (_db.select(
      _db.settings,
    )..where((row) => row.key.equals(key))).getSingleOrNull();
    return _decode(row?.value);
  }

  Future<void> _write(String key, Object? json) => _db
      .into(_db.settings)
      .insertOnConflictUpdate(SettingRow(key: key, value: jsonEncode(json)));

  Future<void> _writeList(List<PageDesign> designs) =>
      _write(listKey, designs.map((design) => design.toJson()).toList());

  static Object? _decode(String? value) {
    if (value == null) return null;
    try {
      return jsonDecode(value);
    } on FormatException {
      return null;
    }
  }

  static List<PageDesign> _listFrom(Object? json) {
    if (json is String) json = _decode(json);
    if (json is! List<Object?>) return const [];
    final seen = <String>{};
    return [
      for (final item in json)
        if (PageDesign.fromJson(item) case final design?)
          if (seen.add(design.id)) design,
    ];
  }
}
