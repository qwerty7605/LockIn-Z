import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/ruler_unit.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';

void main() {
  test('starts with the pen and each tool’s defaults', () {
    const preferences = ToolPreferences();

    expect(preferences.tool, EditorTool.pen);
    expect(preferences.sizeOf(EditorTool.highlighter), 14);
    expect(preferences.eraseWholeStrokes, isFalse);
    expect(preferences.colorOf(EditorTool.pen), EditorTool.pen.defaultColor);
  });

  test('survives a round trip through JSON', () {
    final preferences = const ToolPreferences()
        .withTool(EditorTool.brush)
        .withSize(EditorTool.brush, 8)
        .withColor(EditorTool.pen, 0xFF0000FF)
        .withEraseWholeStrokes(true)
        .withShape(ShapeKind.arrow);

    final restored = ToolPreferences.fromJson(
      jsonDecode(jsonEncode(preferences.toJson())),
    );

    expect(restored.tool, EditorTool.brush);
    expect(restored.sizeOf(EditorTool.brush), 8);
    expect(restored.colorOf(EditorTool.pen), 0xFF0000FF);
    expect(restored.eraseWholeStrokes, isTrue);
    expect(restored.shape, ShapeKind.arrow);
    expect(restored.sizeOf(EditorTool.pen), EditorTool.pen.defaultSize);
  });

  test('ignores unknown tools and bad values', () {
    final preferences = ToolPreferences.fromJson({
      'tool': 'laser',
      'sizes': {'pen': 'big', 'laser': 3, 'brush': 6},
      'colors': {'pen': 1.5},
    });

    expect(preferences.tool, EditorTool.pen);
    expect(preferences.sizeOf(EditorTool.pen), EditorTool.pen.defaultSize);
    expect(preferences.sizeOf(EditorTool.brush), 6);
    expect(preferences.colorOf(EditorTool.pen), EditorTool.pen.defaultColor);
    expect(ToolPreferences.fromJson('junk').tool, EditorTool.pen);
  });

  test('keeps sizes within each tool’s range', () {
    final preferences = const ToolPreferences()
        .withSize(EditorTool.pen, 100)
        .withSize(EditorTool.highlighter, 0);

    expect(preferences.sizeOf(EditorTool.pen), EditorTool.pen.maxSize);
    expect(
      preferences.sizeOf(EditorTool.highlighter),
      EditorTool.highlighter.minSize,
    );
  });

  test('only tools that draw or erase have a size', () {
    expect(EditorTool.values.where((tool) => !tool.hasSize), [
      EditorTool.lasso,
      EditorTool.laser,
    ]);
  });

  test('each tool has sizes saved for one tap, which the user changes', () {
    const start = ToolPreferences();
    expect(start.pinnedSizesOf(EditorTool.pen), [1, 2, 4]);
    expect(start.pinnedSizesOf(EditorTool.eraser), [8, 16, 40]);

    var tools = start
        .withPinnedSize(EditorTool.eraser, 24)
        .withPinnedSize(EditorTool.eraser, 24)
        .withoutPinnedSize(EditorTool.eraser, 8);
    expect(tools.pinnedSizesOf(EditorTool.eraser), [16, 24, 40]);
    expect(tools.pinnedSizesOf(EditorTool.pen), [1, 2, 4]);

    for (final size in [5.0, 6.0, 7.0, 8.0]) {
      tools = tools.withPinnedSize(EditorTool.pen, size);
    }
    expect(
      tools.pinnedSizesOf(EditorTool.pen),
      hasLength(ToolPreferences.maxPinnedSizes),
    );

    final read = ToolPreferences.fromJson(tools.toJson());
    expect(read.pinnedSizesOf(EditorTool.eraser), [16, 24, 40]);
    expect(read.pinnedSizesOf(EditorTool.pen), [1, 2, 4, 5, 6, 7]);
    // Sizes out of range are brought in; junk is left out.
    final damaged = ToolPreferences.fromJson({
      'pinnedSizes': {
        'pen': [100, 'big', 2],
        'lasso': [1],
      },
    });
    expect(damaged.pinnedSizesOf(EditorTool.pen), [2, 10]);
    expect(damaged.pinnedSizesOf(EditorTool.lasso), isEmpty);
  });

  test('the pen and brush remember the kind of ink picked', () {
    const start = ToolPreferences();
    expect(start.strokeToolOf(EditorTool.pen), StrokeTool.pen);

    final tools = start
        .withKind(EditorTool.pen, StrokeTool.fountain)
        .withKind(EditorTool.brush, StrokeTool.marker)
        // Not a pencil kind.
        .withKind(EditorTool.pencil, StrokeTool.marker);
    final read = ToolPreferences.fromJson(tools.toJson());
    expect(read.strokeToolOf(EditorTool.pen), StrokeTool.fountain);
    expect(read.strokeToolOf(EditorTool.brush), StrokeTool.marker);
    expect(read.strokeToolOf(EditorTool.pencil), StrokeTool.pencil);
    expect(
      ToolPreferences.fromJson({
        'kinds': {'pen': 'marker', 'brush': 'unknown'},
      }).kinds,
      isEmpty,
    );
  });

  test('a tape pattern makes tape decorate, and is remembered', () {
    final prefs = const ToolPreferences().withTapePattern(TapePattern.cats);

    expect(prefs.tapePattern, TapePattern.cats);
    expect(prefs.strokeToolOf(EditorTool.tape), StrokeTool.washi);
    final read = ToolPreferences.fromJson(prefs.toJson());
    expect(read.tapePattern, TapePattern.cats);
    expect(read.strokeToolOf(EditorTool.tape), StrokeTool.washi);

    final hides = read.withKind(EditorTool.tape, StrokeTool.tape);
    expect(hides.tapePattern, TapePattern.cats);
    expect(hides.strokeToolOf(EditorTool.tape), StrokeTool.tape);
    expect(hides.withTapePattern(null).tapePattern, isNull);
  });

  test('how round tape ends are is remembered, between 0 and 1', () {
    expect(const ToolPreferences().tapeRoundEnds, 0);
    final prefs = const ToolPreferences().withTapeRoundEnds(0.7);
    expect(ToolPreferences.fromJson(prefs.toJson()).tapeRoundEnds, 0.7);
    expect(const ToolPreferences().withTapeRoundEnds(3).tapeRoundEnds, 1);
  });

  test("the pen button's tool is remembered, nothing included", () {
    expect(const ToolPreferences().penButton, EditorTool.eraser);
    final lasso = const ToolPreferences().withPenButton(EditorTool.lasso);
    expect(
      ToolPreferences.fromJson(lasso.toJson()).penButton,
      EditorTool.lasso,
    );
    final none = lasso.withPenButton(null);
    expect(ToolPreferences.fromJson(none.toJson()).penButton, isNull);
  });

  test('each writing tool remembers how much it steadies its lines', () {
    const none = ToolPreferences();
    expect(none.steadinessOf(EditorTool.pen), 0);

    final set = none
        .withSteadiness(EditorTool.pen, 0.6)
        .withSteadiness(EditorTool.highlighter, 3)
        .withSteadiness(EditorTool.eraser, 0.5)
        .withSteadiness(EditorTool.brush, 0.4)
        .withSteadiness(EditorTool.brush, 0);
    expect(set.steadinessOf(EditorTool.pen), 0.6);
    expect(set.steadinessOf(EditorTool.highlighter), 1);
    // Only tools that write steady their lines, and 0 is the default.
    expect(set.steadinessOf(EditorTool.eraser), 0);
    expect(set.steadiness.keys, {EditorTool.pen, EditorTool.highlighter});

    final restored = ToolPreferences.fromJson(
      jsonDecode(jsonEncode(set.toJson())),
    );
    expect(restored.steadiness, set.steadiness);
    expect(none.toJson().containsKey('steadiness'), isFalse);
    expect(
      ToolPreferences.fromJson({
        'steadiness': {'pen': 'a lot', 'lasso': 0.5, 'pencil': 0.3},
      }).steadiness,
      {EditorTool.pencil: 0.3},
    );
  });

  test('the writing sound is off until turned on, and keeps its volume', () {
    const none = ToolPreferences();
    expect(none.writingSound, isFalse);
    expect(none.writingSoundVolume, 0.7);
    expect(none.toJson().containsKey('writingSound'), isFalse);
    expect(none.toJson().containsKey('writingSoundVolume'), isFalse);

    final set = none.withWritingSound(true).withWritingSoundVolume(0.3);
    final restored = ToolPreferences.fromJson(
      jsonDecode(jsonEncode(set.toJson())),
    );
    expect(restored.writingSound, isTrue);
    expect(restored.writingSoundVolume, 0.3);
    expect(none.withWritingSoundVolume(4).writingSoundVolume, 1);
    expect(
      ToolPreferences.fromJson({
        'writingSound': 'yes',
        'writingSoundVolume': 'loud',
      }).writingSoundVolume,
      0.7,
    );
  });

  test('each tool keeps the sound picked for it, or its own', () {
    const none = ToolPreferences();
    for (final tool in SoundingTool.values) {
      expect(none.writingSoundOf(tool), tool.ownSound);
    }
    expect(none.toJson().containsKey('writingSounds'), isFalse);

    final set = none
        .withWritingSoundOf(SoundingTool.highlighter, WritingSoundKind.chalk)
        .withWritingSoundOf(SoundingTool.eraser, null);
    final restored = ToolPreferences.fromJson(
      jsonDecode(jsonEncode(set.toJson())),
    );
    expect(
      restored.writingSoundOf(SoundingTool.highlighter),
      WritingSoundKind.chalk,
    );
    expect(restored.writingSoundOf(SoundingTool.eraser), isNull);
    expect(
      restored.writingSoundOf(SoundingTool.pencil),
      WritingSoundKind.pencil,
    );
    // Back to its own, which needs no keeping.
    expect(
      restored
          .withWritingSoundOf(SoundingTool.eraser, WritingSoundKind.eraser)
          .withWritingSoundOf(
            SoundingTool.highlighter,
            WritingSoundKind.highlighter,
          )
          .toJson()
          .containsKey('writingSounds'),
      isFalse,
    );
  });

  test("sounds this version doesn't know leave the tool its own", () {
    // As from a backup of a newer app, or one somebody changed.
    for (final json in [
      {'pencil': '../../secret', 'laser': 'chalk', 'marker': 7, 'brush': null},
      ['chalk'],
      'chalk',
      null,
    ]) {
      final read = ToolPreferences.fromJson({'writingSounds': json});
      expect(read.writingSounds, isEmpty, reason: '$json');
    }
  });

  test('the sound is that of the kind of pen picked', () {
    const none = ToolPreferences();
    expect(none.soundingToolOf(EditorTool.pen), SoundingTool.ballpoint);
    expect(
      none
          .withKind(EditorTool.pen, StrokeTool.fountain)
          .soundingToolOf(EditorTool.pen),
      SoundingTool.fountainPen,
    );
    expect(none.soundingToolOf(EditorTool.eraser), SoundingTool.eraser);
    for (final tool in [
      EditorTool.tape,
      EditorTool.shapes,
      EditorTool.lasso,
      EditorTool.text,
      EditorTool.laser,
    ]) {
      expect(none.soundingToolOf(tool), isNull, reason: tool.name);
    }
  });

  test('icons have their names until they are hidden', () {
    const none = ToolPreferences();
    expect(none.iconNames, isTrue);
    expect(none.toJson().containsKey('iconNames'), isFalse);

    ToolPreferences restored(ToolPreferences preferences) =>
        ToolPreferences.fromJson(jsonDecode(jsonEncode(preferences.toJson())));
    final hidden = none.withIconNames(false);
    expect(restored(hidden).iconNames, isFalse);
    expect(restored(hidden.withIconNames(true)).iconNames, isTrue);
    // Other changes leave it as it is.
    expect(hidden.withWritingSound(true).iconNames, isFalse);
    expect(ToolPreferences.fromJson({'iconNames': 'no'}).iconNames, isTrue);
  });

  test('what the ruler measures in is left to where the phone is, until '
      'picked', () {
    const none = ToolPreferences();
    expect(none.rulerUnit, isNull);
    expect(none.toJson().containsKey('rulerUnit'), isFalse);
    final set = none.withRulerUnit(RulerUnit.inches).withWritingSound(true);
    final restored = ToolPreferences.fromJson(
      jsonDecode(jsonEncode(set.toJson())),
    );
    expect(restored.rulerUnit, RulerUnit.inches);
    for (final odd in ['miles', 3, null]) {
      expect(ToolPreferences.fromJson({'rulerUnit': odd}).rulerUnit, isNull);
    }
  });

  test('highlights snap to PDF text unless switched off', () {
    expect(const ToolPreferences().snapHighlights, isTrue);
    final off = const ToolPreferences().withSnapHighlights(false);
    expect(ToolPreferences.fromJson(off.toJson()).snapHighlights, isFalse);
  });

  group('favorite pens', () {
    final blue = const ToolPreferences()
        .withTool(EditorTool.pen)
        .withKind(EditorTool.pen, StrokeTool.fountain)
        .withColor(EditorTool.pen, 0xFF1E5BD8)
        .withSize(EditorTool.pen, 3)
        .withSteadiness(EditorTool.pen, 0.4);

    test('keep a tool just as it was, and set it so again', () {
      final pen = blue.favoriteOf(EditorTool.pen, 'a');
      expect(
        (pen.tool, pen.kind, pen.color, pen.size, pen.steadiness),
        (EditorTool.pen, StrokeTool.fountain, 0xFF1E5BD8, 3.0, 0.4),
      );
      final saved = blue.withFavorite(pen);
      expect(saved.isUsing(pen), isTrue);

      final changed = saved
          .withTool(EditorTool.highlighter)
          .withColor(EditorTool.pen, 0xFFD32F2F)
          .withKind(EditorTool.pen, StrokeTool.pen)
          .withSteadiness(EditorTool.pen, 0);
      expect(changed.isUsing(pen), isFalse);
      final used = changed.withFavoriteUsed(pen);
      expect(used.tool, EditorTool.pen);
      expect(used.isUsing(pen), isTrue);
      expect(used.strokeToolOf(EditorTool.pen), StrokeTool.fountain);
    });

    test('are kept, each once, only for tools that write, up to a dozen', () {
      final pen = blue.favoriteOf(EditorTool.pen, 'a');
      var saved = blue
          .withFavorite(pen)
          .withFavorite(blue.favoriteOf(EditorTool.pen, 'b'));
      expect(saved.favorites, [pen]);
      expect(
        saved.withFavorite(saved.favoriteOf(EditorTool.eraser, 'c')).favorites,
        [pen],
      );

      final restored = ToolPreferences.fromJson(
        jsonDecode(jsonEncode(saved.toJson())),
      );
      expect(restored.favorites, [pen]);
      expect(const ToolPreferences().toJson(), isNot(contains('favorites')));

      for (var i = 0; i < 20; i++) {
        saved = saved.withFavorite(
          FavoritePen(
            id: '$i',
            tool: EditorTool.pencil,
            color: 0xFF000000 + i,
            size: 1,
          ),
        );
      }
      expect(saved.favorites, hasLength(FavoritePen.most));
      expect(saved.withoutFavorite('a').favorites, hasLength(11));
    });

    test("ones that can't be read are left out", () {
      final read = ToolPreferences.fromJson({
        'favorites': [
          {'id': 'a', 'tool': 'pencil', 'color': 0xFF4A4A4F, 'size': 99},
          {'id': 'a', 'tool': 'pen', 'color': 0xFF4A4A4F, 'size': 2},
          {'id': 'b', 'tool': 'eraser', 'color': 0xFF4A4A4F, 'size': 2},
          {'id': 'c', 'tool': 'pen', 'size': 2},
          {'id': 'd', 'tool': 'pen', 'kind': 'washi', 'color': 1, 'size': 2},
          'pen',
        ],
      });
      expect([for (final pen in read.favorites) pen.id], ['a', 'd']);
      // Kept within the tool's sizes and kinds.
      expect(read.favorites.first.size, EditorTool.pencil.maxSize);
      expect(read.favorites.last.kind, isNull);
    });
  });
}
