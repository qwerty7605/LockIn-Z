import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';

/// Where pens are now, on all the places to write on the screen. Fingers
/// that touch while one writes, or right after, are a hand that rests: they
/// don't scroll or tap, also not in another place than the pen's. Tells its
/// listeners when a pen lands.
class PenWatch extends ChangeNotifier {
  final _down = <int>{};
  Duration? _lastAt;

  /// How long after the pen touches fingers are taken for a hand.
  static const quiet = Duration(milliseconds: 600);

  static bool isPen(PointerEvent event) =>
      event.kind == PointerDeviceKind.stylus ||
      event.kind == PointerDeviceKind.invertedStylus;

  /// Whether a pen touches the screen.
  bool get isDown => _down.isNotEmpty;

  /// When a pen last touched it, as events have it.
  Duration? get lastAt => _lastAt;

  /// Whether fingers that touch at [time], as events have it, are a hand
  /// that rests.
  bool restsAt(Duration time) {
    final lastAt = _lastAt;
    return isDown || (lastAt != null && time - lastAt < quiet);
  }

  /// Notes [event], if it's a pen's.
  void follow(PointerEvent event) {
    if (!isPen(event)) return;
    _lastAt = event.timeStamp;
    switch (event) {
      case PointerDownEvent():
        _down.add(event.pointer);
        notifyListeners();
      case PointerUpEvent() || PointerCancelEvent():
        _down.remove(event.pointer);
    }
  }
}
