import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/models/page_image.dart';
import '../database/app_database.dart';
import '../services/text_scanner.dart';
import 'image_repository.dart';
import 'page_repository.dart';

/// The words in the pictures on notebooks' pages, such as photos of
/// handouts, so search finds them. They're read on the device, once for
/// each picture, and kept until its file goes.
class PictureWordsRepository {
  PictureWordsRepository(
    this._db, {
    required this._imageRepository,
    required this._pageRepository,
    this._scanner = const MlKitTextScanner(),
  });

  static const _key = 'picture_words:';

  final AppDatabase _db;
  final ImageRepository _imageRepository;
  final PageRepository _pageRepository;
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

  /// The words that show in the pictures on page [pageId], picture by
  /// picture from the top down. What's cropped off isn't included.
  Future<String> wordsOn(String pageId) async {
    final images = await _pageRepository.getImages(pageId)
      ..sort((a, b) => a.y != b.y ? a.y.compareTo(b.y) : a.x.compareTo(b.x));
    return [
      for (final image in images)
        for (final line in await _linesOf(image.fileId))
          if (_shows(image.crop, line)) line.text,
    ].join('\n');
  }

  static bool _shows(ImageCrop crop, _Line line) =>
      line.x >= crop.left &&
      line.x <= crop.right &&
      line.y >= crop.top &&
      line.y <= crop.bottom;

  /// The lines of text in image file [fileId], kept or else read now.
  Future<List<_Line>> _linesOf(String fileId) async {
    final kept = await (_db.select(
      _db.settings,
    )..where((row) => row.key.equals('$_key$fileId'))).getSingleOrNull();
    if (kept != null) {
      return [
        for (final line in jsonDecode(kept.value) as List<Object?>)
          if (line case [final String text, final num x, final num y])
            (text: text, x: x.toDouble(), y: y.toDouble()),
      ];
    }
    if (_failed.contains(fileId)) return const [];
    final List<_Line> lines;
    try {
      final file = (await _imageRepository.filesOf({fileId}))[fileId];
      if (file == null) return const [];
      final size = await _imageRepository.sizeOf(fileId);
      lines = [
        for (final line in await _scanner.scan(file.path))
          (text: line.text, x: line.x / size.width, y: line.y / size.height),
      ];
    } on Exception {
      _failed.add(fileId);
      return const [];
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
                [line.text, short(line.x), short(line.y)],
            ]),
          ),
        );
    return lines;
  }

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

/// A line of text, and where its middle is, as shares of the picture's
/// width and height.
typedef _Line = ({String text, double x, double y});
