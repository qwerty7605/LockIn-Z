import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart' show getCrc32;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/photo_repository.dart';
import 'package:lockin_z/data/repositories/scan_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/picture_decoder.dart';
import 'package:lockin_z/data/services/scan_store.dart';
import 'package:lockin_z/ui/scan/view_models/scan_view_model.dart';
import 'package:path/path.dart' as p;

import '../helpers/photos.dart';

/// The PNG file of a small picture that says it's [width] by [height].
Uint8List _pngSaying(int width, int height) {
  final bytes = img.encodePng(img.Image(width: 8, height: 8));
  final data = ByteData.sublistView(bytes)
    ..setUint32(16, width)
    ..setUint32(20, height);
  // What the size is in ends with a sum of it.
  data.setUint32(29, getCrc32(Uint8List.sublistView(bytes, 12, 29)));
  return bytes;
}

/// The JPEG file of a small picture that says it's [width] by [height].
Uint8List _jpegSaying(int width, int height, {bool progressive = false}) {
  final bytes = img.encodeJpg(img.Image(width: 8, height: 8));
  final data = ByteData.sublistView(bytes);
  for (var at = 2; ; at += 2 + data.getUint16(at + 2)) {
    if (bytes[at + 1] != 0xC0) continue;
    if (progressive) bytes[at + 1] = 0xC2;
    data
      ..setUint16(at + 5, height)
      ..setUint16(at + 7, width);
    return bytes;
  }
}

/// The GIF file of a small picture that says it's [width] by [height].
Uint8List _gifSaying(int width, int height) {
  final bytes = img.encodeGif(img.Image(width: 8, height: 8));
  ByteData.sublistView(bytes)
    ..setUint16(6, width, Endian.little)
    ..setUint16(8, height, Endian.little);
  return bytes;
}

/// Gives the app its copies of pictures, as the phone does.
class _Pictures extends FakePhotoPicker {
  @override
  Future<void> keep(String path, String target) async {
    await File(target).parent.create(recursive: true);
    await File(path).copy(target);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('photo_test'));
  tearDown(() => root.deleteSync(recursive: true));

  String write(String name, List<int> bytes) =>
      (File(p.join(root.path, name))..writeAsBytesSync(bytes)).path;

  /// Small files that would take hundreds of megabytes to gigabytes once
  /// opened, however small they're shown.
  final bombs = {
    'a PNG just under the most of any picture': _pngSaying(15800, 15800),
    'a PNG of 14 gigabytes': _pngSaying(60000, 60000),
    'a progressive JPEG': _jpegSaying(15000, 15000, progressive: true),
    'a JPEG as big as they go': _jpegSaying(65500, 65500),
    'a GIF': _gifSaying(15000, 15000),
  };

  test('pictures that would fill the memory are never opened', () async {
    for (final MapEntry(key: name, value: bytes) in bombs.entries) {
      await expectLater(
        const PictureDecoder().decode(write('bomb', bytes), maxPixels: 100),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('too big'),
          ),
        ),
        reason: name,
      );
    }
  });

  test('pages photographed go on beside a picture made to close the '
      'app', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final settings = SettingsRepository(db);
    final good = write('good', img.encodeJpg(img.Image(width: 60, height: 80)));
    final picker = _Pictures()
      ..chosen = [
        for (final MapEntry(key: name, value: bytes) in bombs.entries)
          write(name, bytes),
        write('not a picture', utf8.encode('GIF89a')),
        write('empty', const []),
        good,
      ];
    final viewModel = ScanViewModel(
      scanRepository: ScanRepository(
        PhotoRepository(
          settings,
          picker: picker,
          straightener: FakePhotoStraightener(),
        ),
        settings,
        picker: picker,
        store: ScanStore(
          directory: () async => Directory(p.join(root.path, 'scan')),
        ),
      ),
      notebookRepository: NotebookRepository(db),
      settingsRepository: settings,
    );
    addTearDown(viewModel.dispose);
    final reported = <Object>[];
    final before = FlutterError.onError;
    FlutterError.onError = (details) => reported.add(details.exception);
    addTearDown(() => FlutterError.onError = before);
    while (viewModel.isLoading) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }

    expect(await viewModel.choosePictures(), isTrue);
    while (viewModel.readyPages == 0) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }

    // The user sees which can't be read, and the good one is made.
    expect(viewModel.pages, hasLength(picker.chosen.length));
    expect(viewModel.goodPages, 1);
    expect(viewModel.isUnreadable(viewModel.pages.last), isFalse);
    expect(reported, hasLength(picker.chosen.length - 1));
  });
}
