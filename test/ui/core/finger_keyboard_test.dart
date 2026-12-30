import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/finger_keyboard.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/phone_keyboard.dart';

void main() {
  const pen = PointerDeviceKind.stylus;
  final name = find.byKey(const Key('name'));
  final code = find.byKey(const Key('code'));
  late FakePhoneKeyboard keyboard;

  Future<void> pumpForm(WidgetTester tester, {bool hasPen = false}) async {
    keyboard = FakePhoneKeyboard(hasPen: hasPen);
    await tester.pumpWidget(
      MaterialApp(
        home: FingerKeyboard(
          keyboard: keyboard,
          child: Builder(
            builder: (context) => Scaffold(
              resizeToAvoidBottomInset: false,
              body: Column(
                children: [
                  const TextField(key: Key('name'), maxLines: 3),
                  const TextField(key: Key('code')),
                  const SelectableText('Only to read'),
                  TextButton(onPressed: () {}, child: const Text('Paper')),
                  TextButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => const AlertDialog(
                        content: TextField(autofocus: true),
                      ),
                    ),
                    child: const Text('New folder'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  /// Taps, and waits so that the next tap doesn't make it a double one.
  Future<void> tap(
    WidgetTester tester,
    Finder finder, [
    PointerDeviceKind kind = PointerDeviceKind.touch,
  ]) async {
    await tester.tap(finder, kind: kind);
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> leaveAndComeBack(WidgetTester tester) async {
    const away = [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ];
    away.forEach(tester.binding.handleAppLifecycleStateChanged);
    [
      ...away.reversed.skip(1),
      AppLifecycleState.resumed,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    await tester.pump();
  }

  /// The keyboard comes up with all its keys, which takes room from the app.
  void showKeys(WidgetTester tester) {
    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    addTearDown(tester.view.resetViewInsets);
  }

  group('after a pen in a text box, all keys come back', () {
    testWidgets('for a finger in the next one', (tester) async {
      await pumpForm(tester);
      await tap(tester, name, pen);
      expect(keyboard.timesStarted, 0);
      await tap(tester, code);
      expect(keyboard.timesStarted, 1);
      // They stay, so there's nothing more to do.
      await tap(tester, name);
      await tap(tester, code);
      expect(keyboard.timesStarted, 1);
    });

    testWidgets('for a finger in the same one, also beside its words', (
      tester,
    ) async {
      await pumpForm(tester);
      await tap(tester, name, pen);
      await tester.tapAt(tester.getBottomRight(name) - const Offset(4, 4));
      await tester.pump();
      expect(keyboard.timesStarted, 1);
    });

    testWidgets('for a finger that opens a form', (tester) async {
      await pumpForm(tester);
      await tap(tester, name, pen);
      await tap(tester, find.text('New folder'));
      expect(keyboard.timesStarted, 1);
    });

    testWidgets('also if the pen only wrote where a finger had tapped', (
      tester,
    ) async {
      await pumpForm(tester);
      await tap(tester, name);
      await tester.drag(name, const Offset(120, 10), kind: pen);
      await tester.pump(const Duration(milliseconds: 400));
      await tap(tester, name);
      expect(keyboard.timesStarted, 1);
    });

    testWidgets('and pens get their room to write again', (tester) async {
      await pumpForm(tester);
      for (var i = 1; i <= 3; i++) {
        await tap(tester, name, pen);
        await tap(tester, name);
        expect(keyboard.timesStarted, i);
      }
    });
  });

  group('the keyboard is left alone', () {
    testWidgets('with a pen, whichever end of it', (tester) async {
      await pumpForm(tester, hasPen: true);
      await tap(tester, name, pen);
      await tap(tester, code, PointerDeviceKind.invertedStylus);
      await tap(tester, find.text('New folder'), pen);
      await tester.pump(const Duration(seconds: 1));
      expect(keyboard.timesStarted, 0);
    });

    testWidgets('on phones without a pen', (tester) async {
      await pumpForm(tester);
      await tap(tester, name);
      await tap(tester, code);
      await leaveAndComeBack(tester);
      await tap(tester, find.text('New folder'));
      await tester.pump(const Duration(seconds: 1));
      expect(keyboard.timesStarted, 0);
    });

    testWidgets('when a finger taps something else than a text box', (
      tester,
    ) async {
      await pumpForm(tester);
      await tap(tester, name, pen);
      await tap(tester, find.text('Paper'));
      await tap(tester, find.text('Only to read'));
      expect(keyboard.timesStarted, 0);
    });

    testWidgets('while a finger scrolls or holds the text', (tester) async {
      await pumpForm(tester);
      await tap(tester, name, pen);
      await tester.drag(name, const Offset(0, -30));
      await tester.pump(const Duration(milliseconds: 400));
      final finger = await tester.startGesture(tester.getCenter(name));
      const held = Duration(milliseconds: 800);
      await tester.pump(held);
      await finger.up(timeStamp: held);
      await tester.pump(const Duration(milliseconds: 400));
      expect(keyboard.timesStarted, 0);
    });

    testWidgets('while all its keys are there', (tester) async {
      await pumpForm(tester);
      await tap(tester, name, pen);
      showKeys(tester);
      await tap(tester, code);
      expect(keyboard.timesStarted, 0);
      // Until they're closed.
      tester.view.resetViewInsets();
      await tap(tester, code);
      expect(keyboard.timesStarted, 1);
    });
  });

  group('on a phone with a pen, which another app may have used', () {
    const aMoment = Duration(milliseconds: 200);

    testWidgets("all keys are brought if they don't come by themselves", (
      tester,
    ) async {
      await pumpForm(tester, hasPen: true);
      await tap(tester, name);
      expect(keyboard.timesStarted, 0);
      await tester.pump(aMoment);
      expect(keyboard.timesStarted, 1);
      await tap(tester, code);
      await tester.pump(aMoment);
      expect(keyboard.timesStarted, 1);

      await leaveAndComeBack(tester);
      await tap(tester, name);
      await tester.pump(aMoment);
      expect(keyboard.timesStarted, 2);
    });

    testWidgets('not if they do', (tester) async {
      await pumpForm(tester, hasPen: true);
      await tap(tester, name);
      showKeys(tester);
      await tester.pump(aMoment);
      expect(keyboard.timesStarted, 0);
    });

    testWidgets("not if the text box isn't open anymore", (tester) async {
      await pumpForm(tester, hasPen: true);
      await tap(tester, name);
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump(aMoment);
      expect(keyboard.timesStarted, 0);
    });

    testWidgets('not if a pen writes there first', (tester) async {
      await pumpForm(tester, hasPen: true);
      await tap(tester, name);
      await tester.tap(name, kind: pen);
      await tester.pump(const Duration(seconds: 1));
      expect(keyboard.timesStarted, 0);
    });
  });
}
