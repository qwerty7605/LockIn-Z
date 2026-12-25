import 'dart:io';

import 'package:flutter/services.dart';

/// Where a wallpaper goes.
enum WallpaperPlace { lock, home, both }

/// What the phone made of a wallpaper for it.
enum WallpaperAnswer {
  set,

  /// It said yes, but some phones of this maker keep their lock screen as it
  /// is all the same.
  maybeSet,
  refused,
}

/// The pictures behind the phone's lock screen and home screen. Asks
/// Wallpapers.kt.
class Wallpapers {
  const Wallpapers();

  static const _channel = MethodChannel('lockin_z/wallpapers');

  /// How wide and high the phone's whole screen is, in pixels, as it's held
  /// now. Null where the app can't change the wallpaper, as on iOS.
  Future<(int, int)?> screen() async {
    if (!Platform.isAndroid) return null;
    final size = await _channel.invokeListMethod<int>('screen');
    return switch (size) {
      [final width, final height] when width > 0 && height > 0 => (
        width,
        height,
      ),
      _ => null,
    };
  }

  /// Puts the PNG [picture] at [place], instead of what's there.
  Future<WallpaperAnswer> set(Uint8List picture, WallpaperPlace place) async {
    final answer = await _channel.invokeMethod<String>('set', {
      'picture': picture,
      'home': place != WallpaperPlace.lock,
      'lock': place != WallpaperPlace.home,
    });
    return WallpaperAnswer.values.asNameMap()[answer] ??
        WallpaperAnswer.refused;
  }
}
