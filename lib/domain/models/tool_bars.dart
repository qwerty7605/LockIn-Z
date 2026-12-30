import 'package:flutter/foundation.dart';

import 'ready_made_tool_bar.dart';
import 'tool_bar_preferences.dart';

/// Which of the two tool bars.
enum WhichToolBar { first, second }

/// The tool bars, remembered on this device: the one that's always there,
/// and a second one for more tools than fit on one, if it's switched on.
/// Each button is on one of them.
class ToolBars {
  const ToolBars({
    this.first = const ToolBarPreferences(),
    this.second = empty,
    this.hasSecond = false,
  });

  /// A second bar nothing was put on yet. It floats at the other side than
  /// the first one does.
  static const empty = ToolBarPreferences(x: 0, buttons: [], quickPicks: false);

  /// Reads saved bars. Anything missing or unknown falls back to the
  /// default, so what was saved before there was a second bar is the first.
  factory ToolBars.fromJson(Object? json) {
    final first = ToolBarPreferences.fromJson(json);
    final second = json is Map<String, Object?> ? json['second'] : null;
    if (second is! Map<String, Object?>) return ToolBars(first: first);
    final hasSecond = second['on'] == true;
    final read = ToolBarPreferences.secondFromJson(second);
    return ToolBars(
      first: first,
      second: hasSecond
          ? read.copyWith(buttons: _without(read.buttons, first.buttons))
          : read,
      hasSecond: hasSecond,
    );
  }

  final ToolBarPreferences first;

  /// The second bar, or how it was when it was switched off.
  final ToolBarPreferences second;
  final bool hasSecond;

  ToolBarPreferences at(WhichToolBar which) => switch (which) {
    WhichToolBar.first => first,
    WhichToolBar.second => second,
  };

  /// The bars on the screen.
  List<WhichToolBar> get shown => [
    WhichToolBar.first,
    if (hasSecond) WhichToolBar.second,
  ];

  /// Where each bar on the screen is. Until the user picks a place, the first
  /// is at [usual], and the second across from the first.
  Map<WhichToolBar, ToolBarPlace> places(ToolBarPlace usual) {
    final ofFirst = first.place ?? usual;
    return {
      WhichToolBar.first: ofFirst,
      if (hasSecond) WhichToolBar.second: second.place ?? _across(ofFirst),
    };
  }

  static ToolBarPlace _across(ToolBarPlace place) => switch (place) {
    ToolBarPlace.top || ToolBarPlace.floating => ToolBarPlace.bottom,
    ToolBarPlace.bottom => ToolBarPlace.top,
    ToolBarPlace.left => ToolBarPlace.right,
    ToolBarPlace.right => ToolBarPlace.left,
  };

  /// Which bar on the screen has [button], if any.
  WhichToolBar? placeOf(ToolBarButton button) {
    for (final which in shown) {
      if (at(which).buttons.contains(button)) return which;
    }
    return null;
  }

  /// These bars with [bar] as the one [which] is. Its buttons are set with
  /// [withButtons].
  ToolBars withBar(WhichToolBar which, ToolBarPreferences bar) => ToolBars(
    first: which == WhichToolBar.first
        ? bar.copyWith(buttons: first.buttons)
        : first,
    second: which == WhichToolBar.second
        ? bar.copyWith(buttons: second.buttons)
        : second,
    hasSecond: hasSecond,
  );

  /// These bars with [buttons] on the one [which] is. Those that are on the
  /// other one leave it. Null if the first bar would be left without a tool
  /// to write with.
  ToolBars? withButtons(WhichToolBar which, List<ToolBarButton> buttons) {
    final these = [...buttons.toSet()];
    final (ofFirst, ofSecond) = switch (which) {
      WhichToolBar.first => (
        these,
        hasSecond ? _without(second.buttons, these) : second.buttons,
      ),
      WhichToolBar.second => (_without(first.buttons, these), these),
    };
    if (!_hasTool(ofFirst)) return null;
    return ToolBars(
      first: first.copyWith(buttons: ofFirst),
      second: second.copyWith(buttons: ofSecond),
      hasSecond: hasSecond,
    );
  }

  /// What [set] fills the bar [which] with, of what [works] on this device.
  /// What's on the other bar stays there, but for a tool to write with if the
  /// first bar would have none. Empty if there's nothing left to bring.
  List<ToolBarButton> broughtBy(
    ReadyMadeToolBar set,
    WhichToolBar which, {
    required bool Function(ToolBarShortcut shortcut) works,
  }) {
    final all = [
      for (final button in set.buttons)
        if (button.shortcut == null || works(button.shortcut!)) button,
    ];
    if (which == WhichToolBar.second) {
      // It starts without any, so there's no standard one.
      return set == ReadyMadeToolBar.standard
          ? const []
          : _without(all, first.buttons);
    }
    if (!hasSecond) return all;
    final rest = _without(all, second.buttons);
    return _hasTool(rest)
        ? rest
        : [all.firstWhere((button) => button.tool != null), ...rest];
  }

  /// The ready-made bar that the one [which] is now; null once the user
  /// changed its buttons.
  ReadyMadeToolBar? readyMadeOn(
    WhichToolBar which, {
    required bool Function(ToolBarShortcut shortcut) works,
  }) {
    final buttons = at(which).buttons;
    if (buttons.isEmpty) return null;
    for (final set in ReadyMadeToolBar.values) {
      if (listEquals(buttons, broughtBy(set, which, works: works))) return set;
    }
    return null;
  }

  /// These bars with the one [which] filled by [set], in place of what's on
  /// it. Its colors come along unless they're on the other bar already, as
  /// [colorsElsewhere] says, and they go again with it.
  ToolBars withReadyMade(
    ReadyMadeToolBar set,
    WhichToolBar which, {
    required bool Function(ToolBarShortcut shortcut) works,
    required bool colorsElsewhere,
  }) {
    final before = readyMadeOn(which, works: works);
    final bars = withButtons(which, broughtBy(set, which, works: works));
    if (bars == null) return this;
    final bar = bars.at(which);
    if (set.hasColors) {
      return colorsElsewhere
          ? bars
          : bars.withBar(which, bar.withQuickPicks(true));
    }
    if (!(before?.hasColors ?? false) || bar.quickPicks != true) return bars;
    final usual = which == WhichToolBar.first
        ? const ToolBarPreferences()
        : empty;
    return bars.withBar(which, bar.withQuickPicks(usual.quickPicks));
  }

  /// These bars with the second one or without. Switched off, its buttons go
  /// to the end of the first bar, so that none is lost. Switched on again, it
  /// gets back those that are still there.
  ToolBars withSecond(bool on) {
    if (on == hasSecond) return this;
    if (!on) {
      return ToolBars(
        first: first.copyWith(
          buttons: [
            ...first.buttons,
            ..._without(second.buttons, first.buttons),
          ],
        ),
        second: second,
      );
    }
    var back = [
      for (final button in second.buttons)
        if (first.buttons.contains(button)) button,
    ];
    if (!_hasTool(_without(first.buttons, back))) {
      // The first bar keeps its first tool.
      final kept = first.buttons.firstWhere((button) => button.tool != null);
      back = _without(back, [kept]);
    }
    return ToolBars(
      first: first.copyWith(buttons: _without(first.buttons, back)),
      second: second.copyWith(buttons: back),
      hasSecond: true,
    );
  }

  /// These bars without the favorite pen [id], which was deleted.
  ToolBars withoutFavorite(String id) {
    final gone = [ToolBarButton.favorite(id)];
    return ToolBars(
      first: first.copyWith(buttons: _without(first.buttons, gone)),
      second: second.copyWith(buttons: _without(second.buttons, gone)),
      hasSecond: hasSecond,
    );
  }

  static List<ToolBarButton> _without(
    List<ToolBarButton> buttons,
    List<ToolBarButton> others,
  ) => [
    for (final button in buttons)
      if (!others.contains(button)) button,
  ];

  static bool _hasTool(List<ToolBarButton> buttons) =>
      buttons.any((button) => button.tool != null);

  Map<String, Object?> toJson() => {
    ...first.toJson(),
    'second': {...second.toJson(), 'on': hasSecond},
  };
}
