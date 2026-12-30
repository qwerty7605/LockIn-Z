import 'dart:ui' show SemanticsAction;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/guide.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fonts.dart';
import '../../helpers/guide.dart';

const _steps = [
  GuideStep('first', 'The first thing.'),
  GuideStep('missing', "It isn't there."),
  GuideStep('second', 'The second thing.'),
  GuideStep('third', 'The third thing.'),
];

/// A screen with [things] on it for the guide, which [start] shows.
class _Screen {
  final spots = GuideSpots();
  late BuildContext context;
  bool? result;
  var isOver = false;
  var asked = 0;

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(400, 800),
    double text = 1,
    bool still = false,
    required Map<String, Rect> things,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(text),
            disableAnimations: still,
          ),
          child: child!,
        ),
        home: Scaffold(
          body: GuideScope(
            spots: spots,
            child: Builder(
              builder: (context) {
                this.context = context;
                return Stack(
                  children: [
                    for (final MapEntry(key: name, value: at) in things.entries)
                      Positioned.fromRect(
                        rect: at,
                        child: GuideSpot(
                          name,
                          child: TextButton(
                            onPressed: () => tapped.add(name),
                            child: const SizedBox(),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  final tapped = <String>[];

  Future<void> start(
    WidgetTester tester, {
    List<GuideStep> steps = _steps,
    bool isDue = true,
  }) async {
    showGuide(
      context,
      spots: spots,
      steps: steps,
      take: () async {
        asked++;
        return isDue;
      },
    ).then((result) {
      this.result = result;
      isOver = true;
    });
    await tester.pumpAndSettle();
  }
}

/// Three things of an ordinary phone: a button at the top, one at the bottom
/// and a bar.
const _things = {
  'first': Rect.fromLTWH(8, 40, 48, 48),
  'second': Rect.fromLTWH(328, 720, 56, 56),
  'third': Rect.fromLTWH(0, 740, 400, 56),
};

/// As far as the light goes on a phone of 400 by 800.
const _edges = Rect.fromLTRB(2, 2, 398, 798);

Rect _card(WidgetTester tester) => tester.getRect(
  find
      .ancestor(of: find.byType(FilledButton), matching: find.byType(Material))
      .first,
);

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadRealFonts);

  testWidgets('explains what is there, one by one', (tester) async {
    final screen = _Screen();
    await screen.pump(tester, things: _things);
    await screen.start(tester);

    // What isn't there doesn't count.
    expect(find.text('The first thing.'), findsOneWidget);
    expect(find.text('1 of 3'), findsOneWidget);
    expect(litByGuide(tester), _things['first']!.inflate(4));
    await _tap(tester, 'Next');
    expect(find.text('The first thing.'), findsNothing);
    expect(find.text('The second thing.'), findsOneWidget);
    expect(find.text('2 of 3'), findsOneWidget);
    expect(litByGuide(tester), _things['second']!.inflate(4));
    await _tap(tester, 'Next');
    expect(find.text('3 of 3'), findsOneWidget);
    // Not over the edges of the screen.
    expect(litByGuide(tester), const Rect.fromLTRB(2, 736, 398, 798));
    expect(find.text('Skip'), findsNothing);
    expect(screen.isOver, isFalse);

    await _tap(tester, 'Done');
    expect(find.text('The third thing.'), findsNothing);
    expect(screen.result, isTrue);
    expect(screen.tapped, isEmpty);
  });

  testWidgets('ends when the user skips it or goes back', (tester) async {
    final screen = _Screen();
    await screen.pump(tester, things: _things);
    await screen.start(tester);
    await _tap(tester, 'Skip');
    expect(screen.isOver, isTrue);
    expect(screen.result, isFalse);
    expect(find.text('Next'), findsNothing);

    screen.isOver = false;
    await screen.start(tester);
    await _tap(tester, 'Next');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(screen.isOver, isTrue);
    expect(screen.result, isFalse);
    // The screen it's about is still there.
    expect(screen.context.mounted, isTrue);
  });

  testWidgets('a tap on the lit thing goes on, and one in the dark does '
      'nothing', (tester) async {
    final screen = _Screen();
    await screen.pump(tester, things: _things);
    await screen.start(tester);
    await tester.tapAt(const Offset(200, 600));
    await tester.tapAt(_things['second']!.center);
    await tester.pumpAndSettle();
    expect(find.text('1 of 3'), findsOneWidget);

    await tester.tapAt(_things['first']!.center);
    await tester.pumpAndSettle();
    expect(find.text('2 of 3'), findsOneWidget);
    // What's lit isn't used by that.
    expect(screen.tapped, isEmpty);
  });

  testWidgets('a tap on the lit thing can use it, once the guide is gone', (
    tester,
  ) async {
    final screen = _Screen();
    var opened = 0;
    await screen.pump(tester, things: _things);
    await screen.start(
      tester,
      steps: [GuideStep('second', 'Tap it.', onTap: () => opened++)],
    );
    // One thing needs no counting.
    expect(find.text('1 of 1'), findsNothing);
    // Twice, as people do.
    await tester.tapAt(_things['second']!.center);
    await tester.tapAt(_things['second']!.center);
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(screen.result, isTrue);
    expect(screen.context.mounted, isTrue);
  });

  testWidgets('two quick taps on Done leave the screen below it open', (
    tester,
  ) async {
    final screen = _Screen();
    await screen.pump(tester, things: _things);
    await screen.start(tester, steps: [_steps.first]);
    final done = tester.widget<FilledButton>(find.byType(FilledButton));
    done.onPressed!();
    done.onPressed!();
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsNothing);
    expect(screen.context.mounted, isTrue);
    expect(find.byType(Scaffold), findsOneWidget);
  });

  testWidgets('waits for its turn, and only asks for it when it can show', (
    tester,
  ) async {
    final screen = _Screen();
    await screen.pump(tester, things: _things);
    await screen.start(tester, isDue: false);
    expect(screen.isOver, isTrue);
    expect(screen.result, isNull);
    expect(find.text('Next'), findsNothing);

    // Nothing of what it's about is there.
    screen.isOver = false;
    await screen.start(tester, steps: [_steps[1]]);
    expect(screen.isOver, isTrue);
    expect(screen.asked, 1);

    // Something else is in front.
    screen.isOver = false;
    showDialog<void>(
      context: screen.context,
      builder: (context) => const AlertDialog(title: Text('A question')),
    );
    await tester.pumpAndSettle();
    await screen.start(tester);
    expect(screen.isOver, isTrue);
    expect(screen.asked, 1);
    expect(find.text('Next'), findsNothing);
  });

  testWidgets('its card hides nothing of what it is about, wherever that is', (
    tester,
  ) async {
    for (final (size, text) in const [
      (Size(320, 640), 1.0),
      (Size(320, 640), 1.6),
      (Size(412, 915), 1.0),
      (Size(915, 412), 1.0),
      (Size(915, 412), 1.6),
      (Size(800, 1280), 1.0),
      (Size(1280, 800), 1.6),
    ]) {
      final Size(:width, :height) = size;
      for (final at in [
        const Rect.fromLTWH(4, 4, 48, 48),
        Rect.fromLTWH(width - 52, 4, 48, 48),
        Rect.fromLTWH(width - 72, height - 72, 56, 56),
        Rect.fromLTWH(0, 0, width, 56),
        Rect.fromLTWH(0, height - 56, width, 56),
        Rect.fromLTWH(0, 0, 56, height),
        Rect.fromLTWH(width - 56, 0, 56, height),
        // A small phone with big words has no room around that.
        if (text == 1)
          Rect.fromCenter(
            center: size.center(Offset.zero),
            width: 60,
            height: 60,
          ),
      ]) {
        final what = 'at $at, screen $size, words $text';
        final screen = _Screen();
        await screen.pump(tester, size: size, text: text, things: {'it': at});
        await screen.start(
          tester,
          steps: const [
            GuideStep(
              'it',
              'More tools are here, such as the ruler, photos and the '
                  'calculator. The ones you tap go on the toolbar.',
            ),
          ],
        );
        expect(tester.takeException(), isNull, reason: what);
        final card = _card(tester);
        final all = (Offset.zero & size).deflate(15.9);
        expect(all.expandToInclude(card), all, reason: what);
        expect(card.overlaps(litByGuide(tester)!), isFalse, reason: what);
        // The words are whole.
        final words = tester.getRect(find.textContaining('More tools'));
        expect(card.expandToInclude(words), card, reason: what);
        await _tap(tester, 'Done');
      }
    }
  });

  testWidgets('shows on any phone, also where the words need all of it', (
    tester,
  ) async {
    final screen = _Screen();
    const size = Size(480, 320);
    await screen.pump(
      tester,
      size: size,
      text: 3,
      things: const {'it': Rect.fromLTWH(0, 100, 480, 120)},
    );
    await screen.start(
      tester,
      steps: [GuideStep('it', 'It has many words. ' * 9)],
    );
    expect(tester.takeException(), isNull);
    final card = _card(tester);
    expect((Offset.zero & size).expandToInclude(card), Offset.zero & size);
    // It can be read to the end, and left.
    final words = find.ancestor(
      of: find.textContaining('many words'),
      matching: find.byType(Scrollable),
    );
    await tester.drag(words, const Offset(0, -2000));
    await tester.pumpAndSettle();
    final read = tester.state<ScrollableState>(words).position;
    expect(read.maxScrollExtent, greaterThan(0));
    expect(read.pixels, read.maxScrollExtent);
    await _tap(tester, 'Done');
    expect(screen.result, isTrue);
  });

  testWidgets('stays with what it is about when the phone is turned', (
    tester,
  ) async {
    final screen = _Screen();
    await screen.pump(tester, things: _things);
    await screen.start(tester);
    await _tap(tester, 'Next');

    const turned = Rect.fromLTWH(720, 320, 56, 56);
    await screen.pump(
      tester,
      size: const Size(800, 400),
      things: {..._things, 'second': turned},
    );
    await tester.pumpAndSettle();
    expect(find.text('The second thing.'), findsOneWidget);
    expect(litByGuide(tester), turned.inflate(4));
    expect(_card(tester).overlaps(turned), isFalse);

    // Turned back, with it along a side, as a toolbar can be.
    const side = Rect.fromLTWH(344, 0, 56, 800);
    await screen.pump(
      tester,
      things: {..._things, 'second': side}..remove('first'),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(litByGuide(tester), side.inflate(4).intersect(_edges));
    expect(_card(tester).overlaps(side), isFalse);

    // Without it, the words are still there.
    await screen.pump(tester, things: {'first': _things['first']!});
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('The second thing.'), findsOneWidget);
    await _tap(tester, 'Done');
    expect(screen.result, isTrue);
  });

  testWidgets('leaves out what is scrolled out of sight', (tester) async {
    final screen = _Screen();
    await screen.pump(
      tester,
      things: {
        ..._things,
        // A third of it shows.
        'second': const Rect.fromLTWH(10, 780, 60, 60),
        'third': const Rect.fromLTWH(10, 900, 60, 60),
      },
    );
    await screen.start(tester);
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('Next'), findsNothing);
  });

  testWidgets('does not move for people who want things still', (tester) async {
    final screen = _Screen();
    await screen.pump(tester, still: true, things: _things);
    await screen.start(tester);
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.pump();
    // There at once.
    expect(litByGuide(tester), _things['second']!.inflate(4));
  });

  testWidgets('a screen reader says what each is for, and none of what is in '
      'the dark', (tester) async {
    final semantics = tester.ensureSemantics();
    final screen = _Screen();
    await screen.pump(tester, things: _things);
    expect(find.semantics.byAction(SemanticsAction.tap), findsNWidgets(3));
    await screen.start(tester);
    expect(
      tester.getSemantics(find.text('The first thing.')),
      isSemantics(label: 'The first thing.', isLiveRegion: true),
    );
    // Skip and Next.
    expect(find.semantics.byAction(SemanticsAction.tap), findsNWidgets(2));
    semantics.dispose();
  });
}
