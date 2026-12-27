import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show Offset, Rect, Size;

import '../ink/ruled_line.dart';

/// The ruler over the pages: where it lies, how far it's turned, and the
/// fingers that hold it. It stays where it is on the screen while the pages
/// scroll under it. Positions are in the view of the pages, in logical
/// pixels.
class RulerViewModel extends ChangeNotifier {
  /// Half of how thick it is.
  static const halfThickness = 36.0;

  /// How near its edge a line still starts along it.
  static const reach = 20.0;

  /// How near to level, upright or halfway it goes there by itself.
  static const _snap = 2.5 * math.pi / 180;

  /// Null until the view is known: then it's in its middle.
  Offset? _center;
  Size _view = Size.zero;

  /// As far as the fingers turned it, before it snaps.
  double _turned = 0;

  final _fingers = <int, Offset>{};

  /// Whether fingers hold it now.
  bool get isHeld => _fingers.isNotEmpty;
  bool holds(int pointer) => _fingers.containsKey(pointer);

  /// Whether it was touched after the pages were, so that two fingers lifted
  /// off it aren't taken for a tap on them.
  bool wasTouchedLast = false;

  /// In radians, clockwise, from -90° to 90°: it looks the same upside down.
  double get angle {
    final step = math.pi / 4;
    final near = (_turned / step).round() * step;
    final angle = (_turned - near).abs() <= _snap ? near : _turned;
    final half = angle - (angle / math.pi).round() * math.pi;
    return half <= -math.pi / 2 + 1e-9 ? half + math.pi : half;
  }

  /// The angle as people measure it: 0 level, 90 upright, and counting up
  /// as its right end rises.
  int get degrees => (-angle * 180 / math.pi).round() % 180;

  Offset centerIn(Size view) {
    _view = view;
    final center = _center ??= view.center(Offset.zero);
    return _clamped(center);
  }

  /// So that it can't get lost.
  Offset _clamped(Offset center) =>
      Offset(center.dx.clamp(0, _view.width), center.dy.clamp(0, _view.height));

  void down(int pointer, Offset at) {
    // The palm that rests on it too doesn't turn it.
    if (_fingers.length == 2) return;
    _center = _clamped(_center ?? at);
    _fingers[pointer] = at;
    wasTouchedLast = true;
  }

  void move(int pointer, Offset at) {
    final before = _fingers[pointer];
    final center = _center;
    if (before == null || center == null) return;
    _fingers[pointer] = at;
    final other = _fingers.entries
        .where((finger) => finger.key != pointer)
        .firstOrNull
        ?.value;
    if (other == null) {
      _center = center + at - before;
    } else {
      final turn = _between((before - other).direction, (at - other).direction);
      _turned += turn;
      // It stays under both fingers.
      final from = (before + other) / 2;
      _center = (at + other) / 2 + _rotated(center - from, turn);
    }
    notifyListeners();
  }

  void up(int pointer) {
    if (_fingers.remove(pointer) == null) return;
    if (_center case final center?) _center = _clamped(center);
    // It lies as it shows, so the next turn starts there.
    _turned = angle;
    notifyListeners();
  }

  /// Turns it to the next of level, slanted, upright and slanted the other
  /// way, for those who use one finger.
  void turnOn() {
    const step = math.pi / 4;
    _turned = -((-angle / step + 1e-6).floor() + 1) * step;
    notifyListeners();
  }

  /// Where it lies on the page that's shown at [page] in the view and is
  /// [pageWidth] points wide.
  RulerOnPage on(Rect page, double pageWidth) {
    final scale = page.width / pageWidth;
    return RulerOnPage(
      center: ((_clamped(_center ?? Offset.zero)) - page.topLeft) / scale,
      angle: angle,
      halfThickness: halfThickness / scale,
      reach: reach / scale,
    );
  }

  /// How far [to] is from [from], the short way round.
  static double _between(double from, double to) {
    final turn = to - from;
    return turn - (turn / (2 * math.pi)).round() * 2 * math.pi;
  }

  static Offset _rotated(Offset at, double angle) {
    final (sin, cos) = (math.sin(angle), math.cos(angle));
    return Offset(at.dx * cos - at.dy * sin, at.dx * sin + at.dy * cos);
  }
}
