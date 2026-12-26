import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:lockin_z/data/services/pdf_reader.dart';
import 'package:lockin_z/data/services/photo_picker.dart';
import 'package:lockin_z/data/services/photo_straightener.dart';
import 'package:lockin_z/data/services/scan_store.dart';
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

  /// The photos taken one after another, before the user goes back.
  List<String> photos = const [];

  /// The pictures picked, if some are, and whether more than were asked for
  /// are given.
  List<String> chosen = const [];
  bool givesMore = false;

  /// Photos taken while Android had closed the app.
  List<String> lostOnes = const [];

  /// Where photos were put to stay, by where they were.
  final kept = <String, String>{};

  /// Runs while the camera is open.
  Future<void> Function()? whileOpen;

  @override
  Future<String?> takeFullPhoto() async {
    await whileOpen?.call();
    if (error case final error?) throw error;
    if (photos.isEmpty) return null;
    final first = photos.first;
    photos = photos.sublist(1);
    return first;
  }

  @override
  Future<List<String>> choosePhotos({required int most}) async {
    if (error case final error?) throw error;
    return givesMore ? chosen : chosen.take(most).toList();
  }

  @override
  Future<List<String>> lostPhotos() async {
    if (--looksUntilLost > 0) return const [];
    final given = lostOnes;
    lostOnes = const [];
    return given;
  }

  @override
  Future<void> keep(String path, String target) async => kept[path] = target;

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

/// Keeps the pages being photographed in memory.
class MemoryScanStore implements ScanStore {
  MemoryScanStore({this.list});

  String? list;
  final pictures = <String, Uint8List>{};

  /// The photos deleted, in order.
  final deleted = <String>[];

  /// How often everything was deleted.
  int cleared = 0;

  @override
  Future<String?> readList() async => list;

  @override
  Future<void> writeList(String list) async => this.list = list;

  @override
  Future<String> photoPath(String id) async => 'scan/$id.photo';

  @override
  Future<String> picturePath(String id) async => 'scan/$id.jpg';

  @override
  Future<void> writePicture(String id, Uint8List jpeg) async =>
      pictures[id] = jpeg;

  @override
  Future<Uint8List> readPicture(String id) async => pictures[id]!;

  @override
  Future<void> deletePhoto(String id) async => deleted.add(id);

  @override
  Future<void> deletePicture(String id) async => pictures.remove(id);

  /// How often each photo is noted as being opened.
  final openings = <String, int>{};

  @override
  Future<int> opening(String id) async {
    final before = openings[id] ?? 0;
    openings[id] = before + 1;
    return before;
  }

  @override
  Future<void> opened(String id) async => openings.remove(id);

  @override
  Future<void> clear() async {
    list = null;
    pictures.clear();
    openings.clear();
    cleared++;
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

  /// What reading waits for, if anything.
  Future<void>? wait;

  @override
  Future<List<ScannedLine>> scan(String path) async {
    scanned.add(path);
    await wait;
    if (error case final error?) throw error;
    return lines[path] ?? const [];
  }

  /// Reads a page drawn by `FakeOpenPdfPage`, whose path is [pagePath].
  @override
  Future<List<ScannedLine>> scanPixels(PagePixels picture) {
    final [index, turns, part] = picture.pixels;
    return scan(pagePath(index, turns: turns, part: part));
  }

  /// What stands for the path of part [part] of a PDF's page [index], drawn
  /// after [turns] quarter turns. Most pages have only one part.
  static String pagePath(int index, {int turns = 0, int part = 0}) =>
      'page $index turned $turns part $part';
}
