import 'dart:typed_data';

import 'package:lockin_z/data/services/wallpapers.dart';

/// Stands in for the phone's wallpapers.
class FakeWallpapers implements Wallpapers {
  FakeWallpapers([this.size, this.zoom = 1]);

  /// How large the phone's screen is, in pixels; null on one whose wallpaper
  /// can't be changed.
  (int, int)? size;

  /// How many times as large as its screen the phone shows wallpapers.
  double zoom;

  WallpaperAnswer answer = WallpaperAnswer.set;

  /// The wallpapers it was given.
  final taken = <(Uint8List, WallpaperPlace)>[];

  @override
  Future<WallpaperScreen?> screen() async => switch (size) {
    (final width, final height) => (width: width, height: height, zoom: zoom),
    null => null,
  };

  @override
  Future<WallpaperAnswer> set(Uint8List picture, WallpaperPlace place) async {
    taken.add((picture, place));
    return answer;
  }
}
