import 'dart:typed_data';

import 'package:lockin_z/data/services/wallpapers.dart';

/// Stands in for the phone's wallpapers.
class FakeWallpapers implements Wallpapers {
  FakeWallpapers([this.size]);

  /// How large the phone's screen is, in pixels; null on one whose wallpaper
  /// can't be changed.
  (int, int)? size;

  WallpaperAnswer answer = WallpaperAnswer.set;

  /// The wallpapers it was given.
  final taken = <(Uint8List, WallpaperPlace)>[];

  @override
  Future<(int, int)?> screen() async => size;

  @override
  Future<WallpaperAnswer> set(Uint8List picture, WallpaperPlace place) async {
    taken.add((picture, place));
    return answer;
  }
}
