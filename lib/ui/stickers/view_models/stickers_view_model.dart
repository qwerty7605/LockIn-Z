import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/sticker_repository.dart';
import '../../../domain/models/sticker.dart';
import '../../../domain/models/stroke.dart';
import '../../editor/ink/rendered_stroke.dart';
import '../../editor/view_models/page_pictures.dart';

/// The sticker collection: shows the stickers to pick one to put on a page,
/// adds pictures as stickers, and deletes them.
class StickersViewModel extends ChangeNotifier {
  StickersViewModel(this._repository) {
    pictures = PagePictures(
      _repository.load,
      maxBytes: 64 << 20,
      onError: _report,
    );
    // Files left by a save that was cut off.
    unawaited(_repository.deleteUnusedFiles().catchError(_report));
    unawaited(_load());
  }

  final StickerRepository _repository;

  /// The stickers' pictures, decoded small.
  late final PagePictures pictures;

  List<Sticker>? _stickers;
  bool _failed = false;
  bool _disposed = false;
  final _ink = <String, List<RenderedStroke>>{};

  /// The stickers, newest first; null while they load.
  List<Sticker>? get stickers => _stickers;

  /// Whether the stickers couldn't be loaded.
  bool get failed => _failed;

  /// [sticker]'s ink, ready to draw.
  List<RenderedStroke> inkOf(Sticker sticker) => _ink[sticker.id] ??= [
    for (final ink in sticker.ink)
      RenderedStroke(
        Stroke(
          id: '',
          pageId: '',
          tool: ink.tool,
          color: ink.color,
          width: ink.width,
          points: ink.points,
          startedAt: sticker.createdAt,
          pattern: ink.pattern,
          roundEnds: ink.roundEnds,
        ),
      ),
  ];

  /// Adds the pictures in [files] as stickers, [pointsPerPixel] page points
  /// to their pixels. Returns how many couldn't be added, because they're
  /// too big or not pictures.
  Future<int> addPictures(
    List<({String path, String name})> files, {
    required double pointsPerPixel,
  }) async {
    var failed = 0;
    for (final file in files) {
      try {
        await _repository.addPicture(
          file.path,
          name: file.name,
          pointsPerPixel: pointsPerPixel,
        );
      } on ImageImportException {
        failed++;
      }
    }
    if (failed < files.length) await _load();
    return failed;
  }

  /// A copy of the picture on the clipboard, to add with [addPictures];
  /// null if the clipboard holds none.
  Future<({String path, String name})?> clipboardImage() =>
      _repository.clipboardImage();

  /// Deletes [sticker] from the collection. Copies of it on pages stay.
  Future<void> delete(Sticker sticker) async {
    await _repository.deleteSticker(sticker.id);
    _ink.remove(sticker.id);
    await _load();
  }

  Future<void> _load() async {
    try {
      final stickers = await _repository.stickers();
      if (_disposed) return;
      _stickers = stickers;
      _failed = false;
    } catch (error, stackTrace) {
      if (_disposed) return;
      _failed = _stickers == null;
      _report(error, stackTrace);
    }
    notifyListeners();
  }

  void _report(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'stickers',
        context: ErrorDescription('while showing the stickers'),
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    pictures.dispose();
    super.dispose();
  }
}
