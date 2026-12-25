import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:lockin_z/data/services/photo_picker.dart';
import 'package:lockin_z/data/services/photo_straightener.dart';
import 'package:lockin_z/data/services/text_scanner.dart';
import 'package:lockin_z/domain/models/page_look.dart';
import 'package:lockin_z/domain/models/photo_corners.dart';
import 'package:lockin_z/domain/models/schedule_reading.dart';

import 'images.dart';

/// Stands in for the camera and the phone's pictures.
class FakePhotoPicker implements PhotoPicker {
  FakePhotoPicker({this.photo = 'photo.jpg', this.lost});

  /// The photo taken or picked; null if the user backs out.
  String? photo;

  /// The photo taken while Android had closed the app, if any.
  String? lost;

  /// How often it's asked for before it comes in.
  int looksUntilLost = 1;

  /// What opening the camera throws, if anything.
  Object? error;

  /// The photos whose copies were deleted, in order.
  final forgotten = <String>[];

  @override
  Future<String?> takePhoto() async {
    if (error case final error?) throw error;
    return photo;
  }

  @override
  Future<String?> choosePhoto() => takePhoto();

  @override
  Future<String?> lostPhoto() async {
    if (--looksUntilLost > 0) return null;
    final given = lost;
    lost = null;
    return given;
  }

  @override
  Future<void> forget(String path) async => forgotten.add(path);
}

/// Stands in for finding and straightening pages, which take real time.
class FakePhotoStraightener implements PhotoStraightener {
  FakePhotoStraightener({this.page});

  /// The page it finds in every photo.
  PhotoCorners? page;

  /// What straightening throws, if anything.
  Object? error;

  /// What straightening waits for, if anything.
  Future<void>? wait;

  /// The corners of what was straightened, in order.
  final straightened = <PhotoCorners>[];

  /// The looks given to what was straightened, in order, and to what was
  /// shown before.
  final looks = <PageLook>[];
  final previews = <(PhotoCorners, PageLook)>[];

  /// What it makes of any photo: a picture 600 by 800 pixels.
  static final picture = fakeImage(600, 800, format: 'jpeg');

  @override
  Future<PhotoCorners?> findPage(ui.Image photo) async => page;

  @override
  Future<Uint8List> straighten(
    ui.Image photo,
    PhotoCorners corners, {
    PageLook look = PageLook.photo,
  }) async {
    await wait;
    if (error case final error?) throw error;
    straightened.add(corners);
    looks.add(look);
    return picture;
  }

  @override
  Future<ui.Image> preview(
    ui.Image photo,
    PhotoCorners corners, {
    PageLook look = PageLook.photo,
  }) async {
    if (error case final error?) throw error;
    previews.add((corners, look));
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const ui.Color(0xFFFFFFFF), ui.BlendMode.src);
    return recorder.endRecording().toImageSync(60, 80);
  }
}

/// Reads the text a test puts in pictures.
class FakeTextScanner implements TextScanner {
  /// The lines in each picture, by its path.
  final lines = <String, List<ScannedLine>>{};

  /// What reading throws, if anything.
  Exception? error;

  /// The pictures read, in order.
  final scanned = <String>[];

  @override
  Future<List<ScannedLine>> scan(String path) async {
    scanned.add(path);
    if (error case final error?) throw error;
    return lines[path] ?? const [];
  }
}
