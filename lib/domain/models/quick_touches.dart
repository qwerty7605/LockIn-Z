/// Touches with several fingers, or a held finger, that do something
/// rather than draw or scroll. Stored by name, so values can be added but
/// never renamed.
///
/// There's no swipe down with three fingers: many phones take a screenshot
/// with it.
enum QuickTouch {
  twoFingerTap,
  threeFingerTap,
  twoFingerDoubleTap,
  threeFingerSwipeLeft,
  threeFingerSwipeRight,
  threeFingerSwipeUp,
  fingerHold,
}

/// What a quick touch can do. Stored by name, so values can be added but
/// never renamed.
enum QuickTouchAction {
  nothing,
  undo,
  redo,

  /// Switches to the eraser, or back from it to the tool before.
  eraser,

  /// Switches to the lasso, or back from it to the tool before.
  lasso,

  /// Switches to the tool picked before this one.
  lastTool,

  /// Switches one finger between drawing and scrolling.
  hand,
  nextPage,
  previousPage,
  allPages,

  /// Opens the zoom box, or closes it.
  zoomBox,
}

/// What each quick touch does. Two fingers tapping undo and three redo, as
/// in most note apps; the rest do nothing until the user picks.
class QuickTouches {
  const QuickTouches([this._actions = const {}]);

  static const defaults = {
    QuickTouch.twoFingerTap: QuickTouchAction.undo,
    QuickTouch.threeFingerTap: QuickTouchAction.redo,
  };

  /// Only what the user changed.
  final Map<QuickTouch, QuickTouchAction> _actions;

  QuickTouchAction operator [](QuickTouch touch) =>
      _actions[touch] ?? defaults[touch] ?? QuickTouchAction.nothing;

  /// The touches that do something.
  Set<QuickTouch> get used => {
    for (final touch in QuickTouch.values)
      if (this[touch] != QuickTouchAction.nothing) touch,
  };

  QuickTouches withAction(QuickTouch touch, QuickTouchAction action) =>
      QuickTouches({
        for (final MapEntry(:key, :value) in _actions.entries)
          if (key != touch) key: value,
        if (action != (defaults[touch] ?? QuickTouchAction.nothing))
          touch: action,
      });

  bool get isDefault => _actions.isEmpty;

  Map<String, String> toJson() => {
    for (final MapEntry(:key, :value) in _actions.entries) key.name: value.name,
  };

  /// Reads saved touches; unknown ones are left out.
  factory QuickTouches.fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const QuickTouches();
    final touches = QuickTouch.values.asNameMap();
    final actions = QuickTouchAction.values.asNameMap();
    return QuickTouches({
      for (final MapEntry(:key, :value) in json.entries)
        if ((touches[key], actions[value]) case (
          final QuickTouch touch,
          final QuickTouchAction action,
        ))
          touch: action,
    });
  }

  @override
  bool operator ==(Object other) =>
      other is QuickTouches &&
      QuickTouch.values.every((touch) => other[touch] == this[touch]);

  @override
  int get hashCode =>
      Object.hashAll([for (final touch in QuickTouch.values) this[touch]]);
}
