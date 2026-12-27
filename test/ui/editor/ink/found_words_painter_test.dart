import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/readable_color.dart';
import 'package:lockin_z/ui/editor/ink/found_words_painter.dart';
import 'package:lockin_z/ui/editor/view_models/find_view_model.dart';
import 'package:lockin_z/ui/editor/view_models/word_places.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const white = Color(0xFFFFFFFF);
  const black = Color(0xFF000000);
  const darkPaper = Color(0xFF1E1E1E);

  const first = WordPlace([Rect.fromLTRB(10, 10, 40, 20)]);
  const second = WordPlace([
    Rect.fromLTRB(60, 10, 90, 20),
    Rect.fromLTRB(10, 30, 30, 40),
  ]);

  /// How a page 100 by 50 of [paper], drawn twice as big and with [letters]
  /// all over its upper half's lower part, looks with [found] marked.
  Future<Color Function(double x, double y)> draw(
    FoundOnPage found, {
    Color paper = white,
    Color letters = black,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..drawColor(paper, BlendMode.src)
      ..drawRect(const Rect.fromLTRB(0, 30, 200, 34), Paint()..color = letters);
    FoundWordsPainter(
      ValueNotifier(found),
      pageWidth: 100,
      onDark: paper == darkPaper,
    ).paint(canvas, const Size(200, 100));
    final image = recorder.endRecording().toImageSync(200, 100);
    final bytes = (await image.toByteData())!;
    image.dispose();
    return (x, y) {
      final at = ((y * 2).round() * 200 + (x * 2).round()) * 4;
      return Color.fromARGB(
        bytes.getUint8(at + 3),
        bytes.getUint8(at),
        bytes.getUint8(at + 1),
        bytes.getUint8(at + 2),
      );
    };
  }

  test('colors in the words found, and the ones shown in another '
      'color', () async {
    final at = await draw((places: [first, second], shown: second));

    final (yellow, orange) = (at(25, 12), at(75, 12));
    expect(yellow, const Color(0xFFFFE14D));
    expect(orange, const Color(0xFFFFA63D));
    // On both of its lines.
    expect(at(20, 35), orange);
    expect(at(50, 12), white);
    expect(at(80, 35), white);
    // The letters under it stay as they are.
    expect(at(25, 16), black);
    expect(at(75, 16), black);
  });

  test('nothing is colored where nothing was found', () async {
    final at = await draw((places: const [], shown: null));
    for (var x = 0.0; x < 100; x += 5) {
      expect(at(x, 5), white);
    }
  });

  test('letters can be read under the marks, on dark paper too', () async {
    for (final (paper, letters) in [(white, black), (darkPaper, white)]) {
      for (final shown in [null, first]) {
        final at = await draw(
          (places: [first], shown: shown),
          paper: paper,
          letters: letters,
        );
        expect(at(25, 12), isNot(paper));
        expect(
          contrastOf(at(25, 16), at(25, 12)),
          greaterThan(4.5),
          reason: '$letters on $paper, shown: ${shown != null}',
        );
      }
    }
  });

  test('a line around them shows on a dark photo', () async {
    final at = await draw((
      places: [first, second],
      shown: second,
    ), paper: const Color(0xFF101010));
    // As if multiplied, the color itself hardly shows there.
    expect(contrastOf(at(25, 12), const Color(0xFF101010)), lessThan(1.3));
    for (final (x, y) in [(25.0, 8.5), (75.0, 8.5)]) {
      expect(
        contrastOf(at(x, y), const Color(0xFF101010)),
        greaterThan(3),
        reason: 'at $x, $y',
      );
    }
  });

  test('turned words have a turned mark', () async {
    const box = Rect.fromLTRB(30, 20, 70, 30);
    final at = await draw((
      places: const [
        WordPlace([box], angle: math.pi / 2),
      ],
      shown: null,
    ), letters: white);
    expect(at(50, 8), const Color(0xFFFFE14D));
    expect(at(50, 42), const Color(0xFFFFE14D));
    expect(at(35, 25), white);
  });

  test('is drawn again once other words are found', () {
    final found = ValueNotifier<FoundOnPage>((places: const [], shown: null));
    final painter = FoundWordsPainter(found, pageWidth: 100);
    var repaints = 0;
    painter.addListener(() => repaints++);
    found.value = (places: const [first], shown: null);
    expect(repaints, 1);
    expect(
      painter.shouldRepaint(FoundWordsPainter(found, pageWidth: 100)),
      isFalse,
    );
    expect(
      painter.shouldRepaint(
        FoundWordsPainter(found, pageWidth: 100, onDark: true),
      ),
      isTrue,
    );
  });
}
