import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/services/phone_keyboard.dart';

/// Gives fingers the full keyboard again after a pen was used in a text box.
///
/// When a pen taps a text box, keyboards such as Google's make room to write
/// in it by hand: they only show a small bar. In other apps, a finger in the
/// next box brings all the keys back. But Android takes all of Flutter's
/// boxes for the same one, so here the small bar would stay, even once the
/// app is closed and opened again. So this has the keyboard start over.
///
/// Pens still get the small bar, and phones without one never notice.
class FingerKeyboard extends StatefulWidget {
  const FingerKeyboard({
    super.key,
    this.keyboard = const PhoneKeyboard(),
    required this.child,
  });

  final PhoneKeyboard keyboard;
  final Widget child;

  @override
  State<FingerKeyboard> createState() => _FingerKeyboardState();
}

/// What the keyboard is ready for, as far as the app knows.
enum _ReadyFor {
  fingers,
  pens,

  /// Another app may have used it since.
  either,
}

class _FingerKeyboardState extends State<FingerKeyboard> {
  late final AppLifecycleListener _lifecycle;

  _ReadyFor _readyFor = _ReadyFor.fingers;

  /// Looks whether the keys came by themselves.
  Timer? _look;

  /// Whether a pen touched the screen last, so a text box that opens now was
  /// opened with it.
  bool _isPenLast = false;

  PointerDownEvent? _down;

  @override
  void initState() {
    super.initState();
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    FocusManager.instance.addListener(_onFocus);
    _lifecycle = AppLifecycleListener(onResume: _askPhone);
    unawaited(_askPhone());
  }

  /// All apps share the keyboard, so a pen in another one counts too.
  Future<void> _askPhone() async {
    final takesPens = await widget.keyboard.takesPens();
    if (takesPens && _readyFor == _ReadyFor.fingers) {
      _readyFor = _ReadyFor.either;
    }
  }

  /// The text box that's typed in, if there's one.
  EditableTextState? get _box {
    final focused = FocusManager.instance.primaryFocus?.context;
    // Flutter may still name a form that just closed.
    if (focused == null || !focused.mounted) return null;
    final box = focused.findAncestorStateOfType<EditableTextState>();
    return box == null || box.widget.readOnly ? null : box;
  }

  void _onPointer(PointerEvent event) {
    if (event is! PointerDownEvent && event is! PointerUpEvent) return;
    _isPenLast =
        event.kind == PointerDeviceKind.stylus ||
        event.kind == PointerDeviceKind.invertedStylus;
    if (event is PointerDownEvent) _down = event;
    // Pens write as soon as they touch it, fingers have to tap it.
    final picks = _isPenLast
        ? event is PointerDownEvent
        : event is PointerUpEvent && _isTap(event);
    if (picks && _isInBox(event)) _onBox();
  }

  /// A text box opened, or another one than before.
  void _onFocus() {
    if (_box != null) _onBox();
  }

  /// A finger or a pen picked the text box that's typed in.
  void _onBox() {
    _look?.cancel();
    if (_isPenLast) {
      _readyFor = _ReadyFor.pens;
    } else if (_readyFor == _ReadyFor.pens) {
      _bringKeys();
    } else if (_readyFor == _ReadyFor.either) {
      _look = Timer(const Duration(milliseconds: 500), _bringKeys);
    }
  }

  void _bringKeys() {
    // Only the full keyboard takes room from the app, so then it's there.
    if (_box == null || View.of(context).viewInsets.bottom > 0) return;
    _readyFor = _ReadyFor.fingers;
    unawaited(widget.keyboard.startOver());
  }

  /// Whether [up] ends a tap, not scrolling or holding.
  bool _isTap(PointerUpEvent up) {
    final down = _down;
    return down != null &&
        down.pointer == up.pointer &&
        up.timeStamp - down.timeStamp < kLongPressTimeout &&
        (up.position - down.position).distance < kTouchSlop;
  }

  /// Whether [event] is in the text box that's typed in, with the room around
  /// its text.
  bool _isInBox(PointerEvent event) {
    final box = _box;
    if (box == null) return false;
    var area = box.context.findRenderObject();
    box.context.visitAncestorElements((element) {
      if (element.widget is! TextField) return true;
      area = element.renderObject;
      return false;
    });
    return switch (area) {
      RenderBox(hasSize: true) && final field => field.size.contains(
        field.globalToLocal(event.position),
      ),
      _ => false,
    };
  }

  @override
  void dispose() {
    _look?.cancel();
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    FocusManager.instance.removeListener(_onFocus);
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
