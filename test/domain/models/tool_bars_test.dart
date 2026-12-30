import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/tool_bar_preferences.dart';
import 'package:lockin_z/domain/models/tool_bars.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';

void main() {
  const pen = ToolBarButton.tool(EditorTool.pen);
  const eraser = ToolBarButton.tool(EditorTool.eraser);
  const lasso = ToolBarButton.tool(EditorTool.lasso);
  const undo = ToolBarButton.shortcut(ToolBarShortcut.undo);
  const ruler = ToolBarButton.shortcut(ToolBarShortcut.ruler);
  const favorite = ToolBarButton.favorite('a1');
  const first = WhichToolBar.first;
  const second = WhichToolBar.second;

  ToolBars bars(
    List<ToolBarButton> one,
    List<ToolBarButton> two, {
    bool on = true,
  }) => ToolBars(
    first: ToolBarPreferences(buttons: one),
    second: ToolBars.empty.copyWith(buttons: two),
    hasSecond: on,
  );

  test('there is one bar until a second one is switched on', () {
    const usual = ToolBars();
    expect(usual.shown, [first]);
    expect(usual.first.buttons, ToolBarPreferences.standardButtons);
    final two = usual.withSecond(true);
    expect(two.shown, [first, second]);
    expect(two.first.buttons, ToolBarPreferences.standardButtons);
    expect(two.second.buttons, isEmpty);
    expect(two.second.quickPicks, isFalse);
  });

  test('the second is across from the first until the user picks a place', () {
    const usual = ToolBars();
    expect(usual.places(ToolBarPlace.top), {first: ToolBarPlace.top});
    final two = usual.withSecond(true);
    expect(two.places(ToolBarPlace.top), {
      first: ToolBarPlace.top,
      second: ToolBarPlace.bottom,
    });
    expect(two.places(ToolBarPlace.bottom)[second], ToolBarPlace.top);
    for (final place in ToolBarPlace.values) {
      final moved = two.withBar(first, two.first.copyWith(place: place));
      final places = moved.places(ToolBarPlace.top);
      expect(places[first], place);
      expect(places[second], isNot(place));
    }
    final same = two.withBar(
      second,
      two.second.copyWith(place: ToolBarPlace.top),
    );
    expect(same.places(ToolBarPlace.top)[second], ToolBarPlace.top);
  });

  test('moving a bar leaves the buttons as they are', () {
    final now = bars([pen, undo], [eraser]);
    final moved = now.withBar(
      second,
      const ToolBarPreferences(place: ToolBarPlace.left),
    );
    expect(moved.second.place, ToolBarPlace.left);
    expect(moved.second.buttons, [eraser]);
    expect(moved.first.buttons, [pen, undo]);
  });

  test('a button put on one bar leaves the other', () {
    var now = bars([pen, eraser, undo], []);
    now = now.withButtons(second, [undo, ruler])!;
    expect(now.first.buttons, [pen, eraser]);
    expect(now.second.buttons, [undo, ruler]);
    expect(now.placeOf(undo), second);
    expect(now.placeOf(pen), first);
    expect(now.placeOf(lasso), isNull);
    now = now.withButtons(first, [undo, pen, eraser])!;
    expect(now.first.buttons, [undo, pen, eraser]);
    expect(now.second.buttons, [ruler]);
  });

  test('the first bar keeps a tool to write with', () {
    final now = bars([pen, undo], [eraser]);
    expect(now.withButtons(second, [eraser, pen]), isNull);
    expect(now.withButtons(first, [undo]), isNull);
    expect(now.withButtons(second, []), isNotNull);
  });

  test('switched off, its buttons go to the first bar, and come back when '
      "it's on again, but for those taken off meanwhile", () {
    final one = bars([pen, undo], [eraser, ruler, lasso]).withSecond(false);
    expect(one.shown, [first]);
    expect(one.first.buttons, [pen, undo, eraser, ruler, lasso]);
    expect(one.placeOf(ruler), first);

    final again = one.withSecond(true);
    expect(again.first.buttons, [pen, undo]);
    expect(again.second.buttons, [eraser, ruler, lasso]);

    final changed = one.withButtons(first, [lasso, pen, eraser])!;
    final two = changed.withSecond(true);
    expect(two.first.buttons, [pen]);
    expect(two.second.buttons, [eraser, lasso]);

    // Without a tool of its own, the first bar keeps one of them.
    final few = one.withButtons(first, [eraser, lasso])!.withSecond(true);
    expect(few.first.buttons, [eraser]);
    expect(few.second.buttons, [lasso]);
  });

  test('both are kept, and what was saved before is the first one', () {
    final now = ToolBars(
      first: const ToolBarPreferences(
        place: ToolBarPlace.top,
        buttons: [pen, undo],
      ),
      second: ToolBars.empty.copyWith(
        place: ToolBarPlace.floating,
        x: 0.25,
        y: 1,
        vertical: false,
        buttons: [eraser, ruler, favorite],
        quickPicks: true,
      ),
      hasSecond: true,
    );
    final read = ToolBars.fromJson(now.toJson());
    expect(read.hasSecond, isTrue);
    expect(read.first.place, ToolBarPlace.top);
    // Tools that are on neither bar aren't put on one.
    expect(read.first.buttons, [pen, undo]);
    expect(read.second.place, ToolBarPlace.floating);
    expect((read.second.x, read.second.y), (0.25, 1));
    expect(read.second.vertical, isFalse);
    expect(read.second.buttons, [eraser, ruler, favorite]);
    expect(read.second.quickPicks, isTrue);
    expect(ToolBars.fromJson(now.withSecond(false).toJson()).hasSecond, false);

    final before = ToolBars.fromJson(
      const ToolBarPreferences(
        place: ToolBarPlace.left,
        buttons: [eraser],
      ).toJson(),
    );
    expect(before.hasSecond, isFalse);
    expect(before.first.place, ToolBarPlace.left);
    expect(before.first.buttons, [eraser]);
    expect(before.second.buttons, isEmpty);
  });

  test("what can't be read is left out", () {
    for (final second in <Object?>[null, 7, 'on', <Object?>[], true]) {
      final read = ToolBars.fromJson({
        'buttons': ['pen'],
        'second': second,
      });
      expect(read.hasSecond, isFalse);
    }
    final read = ToolBars.fromJson(const {
      'buttons': ['pen', 'eraser'],
      'hiddenTools': ['lasso', 'text'],
      'second': {
        'on': true,
        'place': 'ceiling',
        'x': 'left',
        'y': double.infinity,
        'buttons': ['pen', 'lasso', 'lasso', 7, null, 'shortcut.nothing'],
      },
    });
    expect(read.hasSecond, isTrue);
    expect(read.second.place, isNull);
    expect(read.second.x, inInclusiveRange(0, 1));
    expect(read.second.y, inInclusiveRange(0, 1));
    // Not on both, and no usual tools for a bar without any.
    expect(read.second.buttons, [lasso]);
    expect(read.first.buttons, containsAll([pen, eraser]));
  });

  test('a deleted favorite pen leaves both', () {
    final now = bars([pen, favorite], [eraser]).withoutFavorite('a1');
    expect(now.first.buttons, [pen]);
    final other = bars([pen], [favorite, ruler]).withoutFavorite('a1');
    expect(other.second.buttons, [ruler]);
  });

  test("no button is ever on both or lost, whatever's done", () {
    final all = [
      for (final tool in EditorTool.values) ToolBarButton.tool(tool),
      for (final shortcut in ToolBarShortcut.values)
        ToolBarButton.shortcut(shortcut),
    ];
    final random = math.Random(7);
    var now = const ToolBars();
    var there = now.first.buttons.toSet();
    for (var i = 0; i < 3000; i++) {
      if (random.nextInt(6) == 0) {
        now = now.withSecond(random.nextBool());
      } else {
        final which = now.shown[random.nextInt(now.shown.length)];
        final button = all[random.nextInt(all.length)];
        final on = now.at(which).buttons;
        final takes = on.contains(button);
        final next = now.withButtons(which, [
          for (final other in on)
            if (other != button) other,
          if (!takes) button,
        ]);
        if (next != null) {
          now = next;
          there = {...there, button};
          if (takes) there.remove(button);
        }
      }
      final shown = [for (final which in now.shown) ...now.at(which).buttons];
      expect(shown.toSet(), there);
      expect(shown, hasLength(there.length));
      expect(now.first.buttons.any((button) => button.tool != null), isTrue);
      expect(ToolBars.fromJson(now.toJson()).toJson(), now.toJson());
    }
  });
}
