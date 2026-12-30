import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/text_look.dart';
import '../../core/readable_color.dart';
import '../ink/text_layout.dart';

/// What's typed in a text box, and how its letters and lines look.
class StyledTextController extends TextEditingController {
  StyledTextController({required String text, TextLook? look})
    : _look = look ?? TextLook.plain,
      super(text: text);

  TextLook get look => _look;
  TextLook _look;
  set look(TextLook look) {
    _look = look;
    notifyListeners();
  }

  /// How the next letters typed look, once that's picked with nothing
  /// selected.
  LetterLook? _next;

  /// The line that becomes a list's once the sign typed for it is gone.
  ({int line, LineLook look})? _turning;

  @override
  set value(TextEditingValue value) {
    final before = text;
    final after = value.text;
    if (before != after) {
      final (:start, :end, :inserted) = _changeOf(before, value);
      _look = _look.afterReplacing(
        before,
        start,
        end,
        inserted,
        typed: inserted.isEmpty ? null : _next,
      );
      if (inserted.isNotEmpty) _next = null;
      if (_turning case (:final line, :final look)) {
        final at = _startOf(after, line);
        _look = _look.withLines(after, at, at, (_) => look);
        _turning = null;
      }
    } else if (value.selection != selection) {
      _next = null;
    }
    super.value = value;
  }

  /// What of [before] was replaced to make it [value]: letters typed among
  /// the same ones count as those before the cursor.
  static ({int start, int end, String inserted}) _changeOf(
    String before,
    TextEditingValue value,
  ) {
    final after = value.text;
    final cursor = value.selection.isValid
        ? value.selection.extentOffset
        : after.length;
    final shorter = math.min(before.length, after.length);
    var same = 0;
    while (same < math.min(shorter, after.length - cursor) &&
        before.codeUnitAt(before.length - 1 - same) ==
            after.codeUnitAt(after.length - 1 - same)) {
      same++;
    }
    var start = 0;
    while (start < shorter - same &&
        before.codeUnitAt(start) == after.codeUnitAt(start)) {
      start++;
    }
    return (
      start: start,
      end: before.length - same,
      inserted: after.substring(start, after.length - same),
    );
  }

  static int _startOf(String text, int line) {
    var start = 0;
    for (var i = 0; i < line; i++) {
      start = text.indexOf('\n', start) + 1;
    }
    return start;
  }

  /// What's selected, or where the cursor is; the end before that's known.
  TextSelection get _picked => selection.isValid
      ? selection
      : TextSelection.collapsed(offset: text.length);

  /// How what's selected looks, or what's typed next.
  LetterLook get letters {
    final picked = _picked;
    if (!picked.isCollapsed) return look.letter(picked.start);
    return _next ??
        (picked.start == 0 ? LetterLook.plain : look.letter(picked.start - 1));
  }

  LineLook get line => look.line(TextLook.lineAt(text, _picked.start));

  void changeLetters(LetterLook Function(LetterLook look) change) {
    final picked = _picked;
    if (picked.isCollapsed) {
      _next = change(letters);
      notifyListeners();
    } else {
      look = look.withLetters(picked.start, picked.end, change);
    }
  }

  /// Turns [mark] on, or off if what's selected has it.
  void toggle(LetterMark mark) {
    final on = !letters.has(mark);
    changeLetters((look) => look.marked(mark, on: on));
  }

  void changeLines(LineLook Function(LineLook look) change) {
    final picked = _picked;
    look = look.withLines(text, picked.start, picked.end, change);
  }

  /// Puts [marker] before the lines, or takes it away if they have it.
  void toggleMarker(LineMarker marker) {
    final to = line.marker == marker ? LineMarker.none : marker;
    changeLines(
      (line) => line.copyWith(
        marker: to,
        level: to == LineMarker.none ? 0 : line.level,
        isDone: false,
      ),
    );
  }

  void tick(int index) {
    final start = _startOf(text, index);
    look = look.withLines(
      text,
      start,
      start,
      (line) => line.copyWith(isDone: !line.isDone),
    );
  }

  /// Puts [said] in place of what's selected, as if typed.
  void type(String said) {
    final picked = _picked;
    value = TextEditingValue(
      text: text.replaceRange(picked.start, picked.end, said),
      selection: TextSelection.collapsed(offset: picked.start + said.length),
    );
  }

  /// Makes Enter, Backspace and "- " do in lists what they do elsewhere.
  late final TextInputFormatter lists = TextInputFormatter.withFunction((
    before,
    after,
  ) {
    if (before.text != text || !before.selection.isCollapsed) return after;
    final (:start, :end, :inserted) = _changeOf(before.text, after);
    final at = TextLook.lineAt(text, start);
    // Enter in a line of a list that says nothing yet ends the list, and
    // Backspace before a line takes away its sign first.
    final (int line, bool ends) = switch (inserted) {
      '\n' when start == end => (
        at,
        text.split('\n')[at].isEmpty && look.line(at).marker != LineMarker.none,
      ),
      '' when end == start + 1 && text[start] == '\n' => (
        at + 1,
        before.selection.start == end &&
            look.line(at + 1).marker != LineMarker.none,
      ),
      _ => (at, false),
    };
    if (ends) {
      final from = _startOf(text, line);
      look = look.withLines(
        text,
        from,
        from,
        (line) => line.level > 0
            ? line.copyWith(level: line.level - 1)
            : line.copyWith(marker: LineMarker.none, isDone: false),
      );
      return before;
    }
    if (inserted != ' ' || look.line(at).marker != LineMarker.none) {
      return after;
    }
    final from = _startOf(after.text, at);
    final marker = switch (after.text.substring(from, start + 1)) {
      '- ' || '* ' || '• ' => LineMarker.bullet,
      '1. ' || '1) ' => LineMarker.number,
      '[] ' || '[ ] ' => LineMarker.checkbox,
      _ => null,
    };
    if (marker == null) return after;
    _turning = (line: at, look: look.line(at).copyWith(marker: marker));
    return TextEditingValue(
      text: after.text.replaceRange(from, start + 1, ''),
      selection: TextSelection.collapsed(offset: from),
    );
  });

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final base = style ?? const TextStyle();
    final colors = Theme.of(context).colorScheme;
    final composing = withComposing && value.isComposingRangeValid
        ? value.composing
        : TextRange.empty;
    final spans = <TextSpan>[];
    var start = 0;
    for (final (index, line) in text.split('\n').indexed) {
      // Each line has the one that ends it.
      final end = math.min(start + line.length + 1, text.length);
      final size = look.line(index).size;
      final own = base.copyWith(
        fontSize: (base.fontSize ?? 16) * size.scale,
        fontWeight: size == LineSize.normal ? null : FontWeight.w700,
      );
      for (final run in look.between(start, end)) {
        final looks = isShifted(run.look)
            // Painted higher or lower by the text box.
            ? styleIn(colors, run.look, own).copyWith(
                color: const Color(0x00000000),
                backgroundColor: const Color(0x00000000),
                decoration: TextDecoration.none,
              )
            : styleIn(colors, run.look, own);
        for (final part in _around(run.start, run.end, composing)) {
          final isComposing =
              composing.isValid &&
              !composing.isCollapsed &&
              part.start >= composing.start &&
              part.end <= composing.end;
          spans.add(
            TextSpan(
              text: text.substring(part.start, part.end),
              style: isComposing
                  ? looks.copyWith(
                      decoration: TextDecoration.combine([
                        looks.decoration ?? TextDecoration.none,
                        TextDecoration.underline,
                      ]),
                    )
                  : looks,
            ),
          );
        }
      }
      start = end;
    }
    return TextSpan(style: base, children: spans);
  }

  /// [start] to [end], cut where [range] starts and ends.
  static Iterable<TextRange> _around(
    int start,
    int end,
    TextRange range,
  ) sync* {
    var at = start;
    for (final cut in [range.start, range.end, end]) {
      if (cut > at && cut <= end) {
        yield TextRange(start: at, end: cut);
        at = cut;
      }
    }
  }

  /// How letters look while they're typed, which has to be readable on the
  /// app's own background whatever their color on the page.
  static TextStyle styleIn(
    ColorScheme colors,
    LetterLook look,
    TextStyle base,
  ) {
    final highlight = look.highlight == null ? null : Color(look.highlight!);
    final behind = highlight == null
        ? colors.surfaceContainerHigh
        : Color.alphaBlend(highlight, colors.surfaceContainerHigh);
    final style = letterStyle(look, base);
    if (look.color == null && highlight == null) return style;
    final color = look.color == null
        ? textOn(behind)
        : legible(Color(look.color!), [behind], ratio: 3);
    return style.copyWith(color: color, decorationColor: color);
  }
}
