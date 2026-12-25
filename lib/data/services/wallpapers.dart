import 'dart:io';

import 'package:flutter/services.dart';

/// Where a wallpaper goes.
enum WallpaperPlace { lock, home, both }

/// The phone's whole screen in pixels, as it's held now, and how many times
/// as large as that it shows wallpapers: a little more than once on most
/// phones, which cuts their edges off.
typedef WallpaperScreen = ({int width, int height, double zoom});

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

  /// What wallpapers have to fit. Null where the app can't change them, as
  /// on iOS.
  Future<WallpaperScreen?> screen() async {
    if (!Platform.isAndroid) return null;
    final screen = await _channel.invokeListMethod<num>('screen');
    return switch (screen) {
      [final int width, final int height, final double zoom]
          when width > 0 && height > 0 =>
        (width: width, height: height, zoom: zoom),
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
