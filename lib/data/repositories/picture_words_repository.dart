import 'dart:convert';
import 'dart:ui' show Rect;

import 'package:drift/drift.dart';

import '../../domain/models/page_image.dart';
import '../../domain/models/placed_words.dart';
import '../database/app_database.dart';
import '../services/text_scanner.dart';
import 'image_repository.dart';

/// The words in the pictures on notebooks' pages, such as photos of
/// handouts, for search and the study tools. They're read on the device,
/// once for each picture, and kept until its file goes.
class PictureWordsRepository {
  PictureWordsRepository(
    this._db, {
    required this._imageRepository,
    this._scanner = const MlKitTextScanner(),
  });

  static const _key = 'picture_words:';

  final AppDatabase _db;
  final ImageRepository _imageRepository;
  final TextScanner _scanner;

  /// Files that couldn't be read. They're tried again the next time the app
  /// starts.
  final _failed = <String>{};

  /// The IDs of the pages with a picture that hasn't been read yet.
  Future<Set<String>> unreadPages() async {
    final rows = await _db
        .customSelect(
          'SELECT DISTINCT page_id, image_file_id FROM page_images '
          'WHERE ? || image_file_id NOT IN '
          '(SELECT key FROM settings WHERE key LIKE ?)',
          variables: [
            const Variable<String>(_key),
            const Variable<String>('$_key%'),
          ],
          readsFrom: {_db.pageImages, _db.settings},
        )
        .get();
    return {
      for (final row in rows)
        if (!_failed.contains(row.read<String>('image_file_id')))
          row.read<String>('page_id'),
    };
  }

  /// The words that show in [image]. What's cropped off isn't included.
  Future<String> wordsIn(PageImage image) async => [
    for (final line in await _linesOf(image.fileId))
      if (_shows(image.crop, line)) line.text,
  ].join('\n');

  /// The lines [wordsIn] gives for [image], and where each word is, as
  /// shares of the whole picture's width and height. A picture read before
  /// the app kept the places is read once more, which takes a moment. If that
  /// fails, nobody knows where the words are.
  Future<List<PlacedWords>> placedIn(PageImage image) async => [
    for (final line in await _linesOf(image.fileId, withPlaces: true))
      if (_shows(image.crop, line)) PlacedWords(line.text, line.boxes),
  ];

  static bool _shows(ImageCrop crop, _Line line) =>
      line.x >= crop.left &&
      line.x <= crop.right &&
      line.y >= crop.top &&
      line.y <= crop.bottom;

  /// The lines of text in image file [fileId], kept or else read now, or
  /// again if they were kept without places and that's what's wanted.
  Future<List<_Line>> _linesOf(String fileId, {bool withPlaces = false}) async {
    final row = await (_db.select(
      _db.settings,
    )..where((row) => row.key.equals('$_key$fileId'))).getSingleOrNull();
    final kept = row == null ? null : _linesFrom(row.value);
    if (kept != null &&
        !(withPlaces &&
            kept.any((line) => !PlacedWords(line.text, line.boxes).isPlaced))) {
      return kept;
    }
    if (_failed.contains(fileId)) return kept ?? const [];
    final List<_Line> lines;
    try {
      final file = (await _imageRepository.filesOf({fileId}))[fileId];
      if (file == null) return kept ?? const [];
      final size = await _imageRepository.sizeOf(fileId);
      lines = [
        for (final line in await _scanner.scan(file.path))
          (
            text: line.text,
            x: line.x / size.width,
            y: line.y / size.height,
            boxes: _sharesOf(size, line.placed.boxes),
          ),
      ];
    } on Exception {
      _failed.add(fileId);
      return kept ?? const [];
    }
    // Three decimals are plenty to know what a crop leaves.
    double short(double share) => (share * 1000).round() / 1000;
    await _db
        .into(_db.settings)
        .insertOnConflictUpdate(
          SettingRow(
            key: '$_key$fileId',
            value: jsonEncode([
              for (final line in lines)
                [
                  line.text,
                  short(line.x),
                  short(line.y),
                  PlacedWords(line.text, line.boxes).toNumbers(scale: _parts),
                ],
            ]),
          ),
        );
    return lines;
  }

  /// How many parts a picture's sides are cut into to keep where a word is,
  /// so that whole numbers do: a letter on a long picture still has several.
  static const _parts = 10000.0;

  /// [boxes] in a picture of [size], as shares of its width and height.
  static List<Rect> _sharesOf(
    ({int width, int height}) size,
    List<Rect> boxes,
  ) => [
    for (final box in boxes)
      Rect.fromLTRB(
        box.left / size.width,
        box.top / size.height,
        box.right / size.width,
        box.bottom / size.height,
      ),
  ];

  /// The lines kept as [json]. Those from before the app kept where each word
  /// is have no boxes.
  static List<_Line> _linesFrom(String json) => [
    for (final line in jsonDecode(json) as List<Object?>)
      if (line case [
        final String text,
        final num x,
        final num y,
        ...final boxes,
      ])
        (
          text: text,
          x: x.toDouble(),
          y: y.toDouble(),
          boxes: PlacedWords.boxesFrom(boxes.firstOrNull, scale: _parts),
        ),
  ];

  /// Forgets the words of pictures whose files are gone.
  Future<void> deleteUnused() => _db.customUpdate(
    'DELETE FROM settings WHERE key LIKE ? '
    'AND substr(key, ?) NOT IN (SELECT id FROM image_files)',
    variables: [
      const Variable<String>('$_key%'),
      const Variable<int>(_key.length + 1),
    ],
    updates: {_db.settings},
    updateKind: UpdateKind.delete,
  );
}

/// A line of text, where its middle is, and the box around each of its
/// words, as shares of the picture's width and height.
typedef _Line = ({String text, double x, double y, List<Rect> boxes});
