import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/text_look.dart';
import 'package:lockin_z/ui/editor/widgets/styled_text_controller.dart';

void main() {
  late StyledTextController typing;

  setUp(() => typing = StyledTextController(text: ''));
  tearDown(() => typing.dispose());

  /// Types as a keyboard does, through the box's formatter.
  void write(String text, int cursor) {
    final after = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: cursor),
    );
    typing.value = typing.lists.formatEditUpdate(typing.value, after);
  }

  void type(String said) {
    for (final letter in said.split('')) {
      final at = typing.selection.isValid
          ? typing.selection.start
          : typing.text.length;
      write(typing.text.replaceRange(at, at, letter), at + 1);
    }
  }

  void backspace() {
    final at = typing.selection.start;
    write(typing.text.replaceRange(at - 1, at, ''), at - 1);
  }

  test('bold with nothing selected is for what is typed next', () {
    type('a ');
    typing.toggle(LetterMark.bold);
    type('bold');
    typing.toggle(LetterMark.bold);
    type(' word');

    expect(typing.text, 'a bold word');
    expect(typing.look.runs.map((run) => (run.start, run.end)), [(2, 6)]);
  });

  test(
    'bold with a word selected is for that word, and again turns it off',
    () {
      type('a bold word');
      typing.selection = const TextSelection(baseOffset: 2, extentOffset: 6);

      typing.toggle(LetterMark.bold);
      expect(typing.letters.has(LetterMark.bold), isTrue);
      expect(typing.look.runs.single.start, 2);

      typing.toggle(LetterMark.bold);
      expect(typing.look.isPlain, isTrue);
    },
  );

  test('a letter typed among the same ones goes where the cursor is', () {
    type('aa');
    typing.selection = const TextSelection(baseOffset: 0, extentOffset: 1);
    typing.toggle(LetterMark.bold);
    typing.selection = const TextSelection.collapsed(offset: 1);

    type('a');

    expect(typing.look.runs.map((run) => (run.start, run.end)), [(0, 2)]);
  });

  test('Enter goes on with a list, and ends it on an empty line', () {
    typing.toggleMarker(LineMarker.number);
    type('one\ntwo\n');
    expect(typing.look.markersOf(typing.text), ['1.', '2.', '3.']);

    type('\n');

    expect(typing.text, 'one\ntwo\n');
    expect(typing.look.markersOf(typing.text), ['1.', '2.', '']);
  });

  test('Enter on an empty line of a smaller list goes to the larger one', () {
    typing.toggleMarker(LineMarker.bullet);
    type('one\n');
    typing.changeLines((line) => line.copyWith(level: 1));

    type('\n');

    expect(typing.look.line(1).level, 0);
    expect(typing.look.line(1).marker, LineMarker.bullet);
  });

  test('Backspace before a line takes its sign away first', () {
    typing.toggleMarker(LineMarker.bullet);
    type('one\n');

    backspace();
    expect(typing.text, 'one\n');
    expect(typing.look.line(1).marker, LineMarker.none);

    backspace();
    expect(typing.text, 'one');
    expect(typing.look.line(0).marker, LineMarker.bullet);
  });

  for (final (said, marker) in [
    ('- ', LineMarker.bullet),
    ('* ', LineMarker.bullet),
    ('1. ', LineMarker.number),
    ('[] ', LineMarker.checkbox),
  ]) {
    test('"$said" at the start of a line starts a list', () {
      type('Buy:\n${said}milk');

      expect(typing.text, 'Buy:\nmilk');
      expect(typing.look.line(0).marker, LineMarker.none);
      expect(typing.look.line(1).marker, marker);
    });
  }

  test('a dash within a line stays one', () {
    type('5 - 3');

    expect(typing.text, '5 - 3');
    expect(typing.look.isPlain, isTrue);
  });

  test('ticks one line', () {
    typing.toggleMarker(LineMarker.checkbox);
    type('one\ntwo');

    typing.tick(1);

    expect(typing.look.line(0).isDone, isFalse);
    expect(typing.look.line(1).isDone, isTrue);
  });

  test('types a sign in place of what is selected', () {
    type('2 x 3');
    typing.selection = const TextSelection(baseOffset: 2, extentOffset: 3);

    typing.type('×');

    expect(typing.text, '2 × 3');
    expect(typing.selection.start, 3);
  });
}
