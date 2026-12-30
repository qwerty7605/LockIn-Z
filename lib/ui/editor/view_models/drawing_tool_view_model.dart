import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show Offset, Rect, Size;

import '../ink/guide.dart';

/// A tool over the pages to draw along, such as the ruler: where it lies, how
/// far it's turned, and the fingers that hold it. It stays where it is on the
/// screen while the pages scroll under it. Positions are in the view of the
/// pages, in logical pixels.
abstract class DrawingToolViewModel extends ChangeNotifier {
  /// Null until the view is known: then it [startsAt] a place there.
  Offset? _center;

  /// How big the view of the pages is.
  Size get view => _view;
  Size _view = Size.zero;

  /// As far as the fingers turned it, in radians, clockwise. It lies at the
  /// nearest whole degree.
  double _turned = 0;

  final _fingers = <int, Offset>{};

  /// Where it lay before the fingers on it now, and since when they are.
  (Offset?, double, Duration)? _before;

  /// Whether a pen holds it instead.
  bool _byPen = false;

  /// The degree it lay at long enough to be meant, and since when it's at
  /// the one it's at now.
  int _meant = 0;
  Duration _since = Duration.zero;

  /// Fingers seldom lift straight up. A turn as short before that, and as
  /// small, isn't meant.
  static const _lifting = Duration(milliseconds: 120);
  static const _slip = 3;

  /// The finger or pen that drags one of its handles.
  int? _onHandle;

  /// Whether fingers hold it now.
  bool get isHeld => _fingers.isNotEmpty || _onHandle != null;
  bool holds(int pointer) =>
      pointer == _onHandle || _fingers.containsKey(pointer);

  /// Whether it was touched after the pages were, so that two fingers lifted
  /// off it aren't taken for a tap on them.
  bool wasTouchedLast = false;

  static const _degree = math.pi / 180;

  /// After how many degrees it looks the same again.
  int get turnsIn => 360;

  /// Whether two fingers turn it.
  bool get canTurn => true;

  int get _wholeDegrees => (_turned / _degree).round();

  /// The angle as people measure it, from 0: counting up as its right end
  /// rises.
  int get degrees => -_wholeDegrees % turnsIn;

  /// In radians, clockwise.
  double get angle => -degrees * _degree;

  /// Where its middle is in the [view] when it's just put there.
  Offset get startsAt => view.center(Offset.zero);

  Offset centerIn(Size view) {
    _view = view;
    final center = _center ??= startsAt;
    return _clamped(center);
  }

  /// So that it can't get lost.
  Offset _clamped(Offset center) =>
      Offset(center.dx.clamp(0, _view.width), center.dy.clamp(0, _view.height));

  void down(int pointer, Offset at, Duration time, {bool isPen = false}) {
    // The palm that rests on it too doesn't turn it.
    if (_fingers.length == (canTurn ? 2 : 1)) return;
    if (_fingers.isEmpty) {
      _before = (_center, _turned, time);
      _byPen = isPen;
    }
    _center = _clamped(_center ?? at);
    _fingers[pointer] = at;
    _meant = _wholeDegrees;
    wasTouchedLast = true;
  }

  /// A finger on it moved. While something is drawn beside it, it stays
  /// [still], as if the hand pressed it on the paper.
  void move(int pointer, Offset at, Duration time, {bool still = false}) {
    final before = _fingers[pointer];
    final center = _center;
    if (before == null || center == null) return;
    _fingers[pointer] = at;
    if (still) return;
    final other = _fingers.entries
        .where((finger) => finger.key != pointer)
        .firstOrNull
        ?.value;
    if (other == null) {
      _center = center + at - before;
    } else {
      final was = _wholeDegrees;
      final turn = _between((before - other).direction, (at - other).direction);
      _turned += turn;
      if (_wholeDegrees != was) {
        if (time - _since > _lifting) _meant = was;
        _since = time;
      }
      // It stays under both fingers.
      final from = (before + other) / 2;
      _center = (at + other) / 2 + _rotated(center - from, turn);
    }
    notifyListeners();
  }

  void up(int pointer, Duration time) {
    final two = _fingers.length == 2;
    if (_fingers.remove(pointer) == null) return;
    if (_center case final center?) _center = _clamped(center);
    if (two) {
      final slipped = (_wholeDegrees - _meant).abs();
      if (time - _since <= _lifting && slipped <= _slip) {
        _turned = _meant * _degree;
      }
      // The next turn starts from what it shows.
      _turned = _wholeDegrees * _degree;
    }
    notifyListeners();
  }

  /// A pen landed at [time]: what touches the tool is the hand that holds the
  /// pen, or one that holds the tool in place. If it came just before, the
  /// tool goes back to where it lay.
  void penLanded(Duration time) {
    if (_fingers.isEmpty || _byPen) return;
    _fingers.clear();
    if (_before case (final center, final turned, final since)
        when time - since < _settling) {
      _center = center;
      _turned = turned;
    }
    notifyListeners();
  }

  /// How long before the pen its hand can come down.
  static const _settling = Duration(milliseconds: 800);

  /// Turns it round its middle to [degrees], counted as people do.
  void turnTo(int degrees) {
    if (degrees % turnsIn == this.degrees) return;
    _turned = -(degrees % turnsIn) * _degree;
    notifyListeners();
  }

  /// [pointer] came down on one of its handles, to drag that; false if
  /// another drags one.
  bool takeHandle(int pointer) {
    if (_onHandle != null) return false;
    _onHandle = pointer;
    wasTouchedLast = true;
    return true;
  }

  void dropHandle(int pointer) {
    if (pointer == _onHandle) _onHandle = null;
  }

  /// Where it lies on the page that's shown at [page] in the view and is
  /// [pageWidth] points wide.
  ToolOnPage on(Rect page, double pageWidth);

  /// As [on], for its middle.
  ToolPlace placeOn(Rect page, double pageWidth) {
    final pixel = pageWidth / page.width;
    return ToolPlace(
      middle: (_clamped(_center ?? Offset.zero) - page.topLeft) * pixel,
      pixel: pixel,
      angle: angle,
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
