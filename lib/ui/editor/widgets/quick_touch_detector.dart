import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';

import '../../../domain/models/quick_touches.dart';

/// Finds quick touches among the touches on the pages: quick taps with two
/// or three fingers, two such taps with two, swipes with three, and one
/// finger held still. Fingers that move, stay long, or come while a pen is
/// writing, as a palm does, are let be, so they still draw, scroll and zoom.
class QuickTouchDetector {
  QuickTouchDetector({required this.onTouch});

  final void Function(QuickTouch touch) onTouch;

  /// The touches to look for. A two-finger tap waits to see if a second
  /// follows only while two of them do something too.
  Set<QuickTouch> touches = const {};

  /// The longest a tap's fingers stay down.
  static const tapTime = Duration(milliseconds: 350);

  /// How soon after a two-finger tap a second one starts to count with it.
  static const doubleTapGap = Duration(milliseconds: 300);
  static const holdTime = Duration(milliseconds: 550);

  /// How long after the pen touches fingers are taken for a palm.
  static const penQuiet = Duration(milliseconds: 600);

  /// How far a finger may move, in logical pixels, and still tap or hold.
  static const slop = 24.0;

  /// How far three fingers go together to swipe.
  static const swipeDistance = 80.0;

  /// Where each finger down landed, and where it is now.
  final _landed = <int, Offset>{};
  final _now = <int, Offset>{};
  final _pens = <int>{};
  Duration _start = Duration.zero;
  Duration? _penAt;

  /// The most fingers down at once since the first landed.
  int _most = 0;
  bool _moved = false;

  /// Whether these fingers did something already, or can't.
  bool _over = false;
  Timer? _hold;

  /// Whether a two-finger tap waits to see if a second follows.
  bool _firstTap = false;
  Timer? _waitingTap;

  /// The most fingers down at once in the touch going on now; 0 if none.
  int get fingers => _landed.isEmpty ? 0 : _most;

  static bool _isPen(PointerEvent event) =>
      event.kind == PointerDeviceKind.stylus ||
      event.kind == PointerDeviceKind.invertedStylus;

  void down(PointerDownEvent event) {
    if (_isPen(event)) {
      _pens.add(event.pointer);
      _penAt = event.timeStamp;
      _over = true;
      _stopHold();
      _settleFirstTap();
      return;
    }
    if (event.kind != PointerDeviceKind.touch) return;
    if (_landed.isEmpty) {
      _start = event.timeStamp;
      _most = 0;
      _moved = false;
      _over =
          _pens.isNotEmpty ||
          (_penAt != null && event.timeStamp - _penAt! < penQuiet);
      if (_firstTap) {
        // The second tap has as long as a tap takes to end.
        _waitingTap?.cancel();
        _waitingTap = Timer(tapTime, _settleFirstTap);
      }
    }
    _landed[event.pointer] = event.position;
    _now[event.pointer] = event.position;
    _most = math.max(_most, _landed.length);
    if (_most > 2) _settleFirstTap();
    _stopHold();
    if (_landed.length == 1 &&
        !_over &&
        touches.contains(QuickTouch.fingerHold)) {
      _hold = Timer(holdTime, () {
        if (_landed.length == 1 && !_moved && !_over) {
          _over = true;
          onTouch(QuickTouch.fingerHold);
        }
      });
    }
  }

  void move(PointerMoveEvent event) {
    if (_isPen(event)) {
      _penAt = event.timeStamp;
      return;
    }
    final landed = _landed[event.pointer];
    if (landed == null) return;
    _now[event.pointer] = event.position;
    if (!_moved && (event.position - landed).distance > slop) {
      _moved = true;
      _stopHold();
      _settleFirstTap();
    }
    if (!_over && _landed.length == 3 && _most == 3) _swipe();
  }

  void up(PointerUpEvent event) => _lift(event);

  void cancel(PointerCancelEvent event) {
    if (_landed.containsKey(event.pointer)) {
      _over = true;
      _settleFirstTap();
    }
    _lift(event);
  }

  void _lift(PointerEvent event) {
    if (_pens.remove(event.pointer)) {
      _penAt = event.timeStamp;
      return;
    }
    if (_landed.remove(event.pointer) == null) return;
    _now.remove(event.pointer);
    if (_landed.isNotEmpty) return;
    _stopHold();
    final tap = !_over && !_moved && event.timeStamp - _start <= tapTime;
    if (tap && _most == 2 && _firstTap) {
      _firstTap = false;
      _waitingTap?.cancel();
      _waitingTap = null;
      onTouch(QuickTouch.twoFingerDoubleTap);
      return;
    }
    _settleFirstTap();
    if (!tap) return;
    switch (_most) {
      case 2:
        _twoFingerTap();
      case 3:
        _send(QuickTouch.threeFingerTap);
    }
  }

  void _swipe() {
    var shift = Offset.zero;
    for (final MapEntry(key: pointer, value: landed) in _landed.entries) {
      shift += _now[pointer]! - landed;
    }
    shift /= _landed.length.toDouble();
    final across = shift.dx.abs();
    final along = shift.dy.abs();
    final swipe = across > swipeDistance && across > 2 * along
        ? (shift.dx < 0
              ? QuickTouch.threeFingerSwipeLeft
              : QuickTouch.threeFingerSwipeRight)
        : -shift.dy > swipeDistance && along > 2 * across
        ? QuickTouch.threeFingerSwipeUp
        : null;
    if (swipe != null && touches.contains(swipe)) {
      _over = true;
      onTouch(swipe);
    }
  }

  void _twoFingerTap() {
    if (!touches.contains(QuickTouch.twoFingerDoubleTap)) {
      _send(QuickTouch.twoFingerTap);
      return;
    }
    // A touch that starts in time cancels this, and settles it as it ends.
    _firstTap = true;
    _waitingTap = Timer(doubleTapGap, _settleFirstTap);
  }

  /// Sends the two-finger tap that waited for a second, now that none
  /// will come.
  void _settleFirstTap() {
    _waitingTap?.cancel();
    _waitingTap = null;
    if (!_firstTap) return;
    _firstTap = false;
    _send(QuickTouch.twoFingerTap);
  }

  void _send(QuickTouch touch) {
    if (touches.contains(touch)) onTouch(touch);
  }

  void _stopHold() {
    _hold?.cancel();
    _hold = null;
  }

  void dispose() {
    _stopHold();
    _waitingTap?.cancel();
  }
}
