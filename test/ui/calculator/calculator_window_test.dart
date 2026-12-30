import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/ui/calculator/view_models/calculator_view_model.dart';
import 'package:lockin_z/ui/calculator/widgets/calculator_window.dart';
import 'package:lockin_z/ui/core/floating_window.dart';
import 'package:lockin_z/ui/editor/ink/page_image_frame.dart';
import 'package:lockin_z/ui/editor/view_models/editor_view_model.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/app.dart';
import '../../helpers/database.dart';
import '../../helpers/files.dart';

void main() {
  late CalculatorViewModel calculator;

  /// The app with the calculator over it, open.
  Future<void> pump(
    WidgetTester tester,
    AppDatabase db, {
    Size size = const Size(400, 800),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    calculator = CalculatorViewModel(
      settingsRepository: SettingsRepository(db),
    );
    addTearDown(calculator.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: calculator,
        child: MaterialApp(
          builder: (context, child) => CalculatorLayer(child: child!),
          home: const Scaffold(body: Text('The app')),
        ),
      ),
    );
    await calculator.open();
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, List<String> keys) async {
    for (final key in keys) {
      await tester.ensureVisible(find.text(key).last);
      await tester.tap(find.text(key).last);
      await tester.pumpAndSettle();
    }
  }

  testWidgetsWithDatabase('works out a sum and puts it on the page', (
    tester,
    db,
  ) async {
    await pump(tester, db);
    final toPage = find.byTooltip('Put it on the page');
    // There's no page.
    expect(toPage, findsNothing);
    String? inserted;
    final notebook = Object();
    calculator.pageTouched(notebook, (text) => inserted = text);
    await tester.pumpAndSettle();
    expect(toPage, findsOneWidget);

    await press(tester, ['1', '2', '×', '3']);
    expect(find.text('= 36'), findsOneWidget);
    await press(tester, ['+', '√', '1', '6', '=']);
    expect(find.text('40'), findsOneWidget);
    // Goes on with the result, while a digit starts anew.
    await press(tester, ['÷', '8', '=']);
    expect(find.text('5'), findsNWidgets(2));
    await press(tester, ['7']);
    expect(find.text('7'), findsNWidgets(2));

    await press(tester, ['÷', '0', '=']);
    expect(find.text("Can't divide by 0"), findsOneWidget);
    await press(tester, ['⌫', '2']);
    expect(find.text('= 3.5'), findsOneWidget);

    await press(tester, ['C', 'More', 'sin', '3', '0', '( )', '=']);
    expect(find.text('0.5'), findsOneWidget);
    // It stays open, for the next one.
    await tester.tap(toPage);
    await tester.pumpAndSettle();
    expect(inserted, 'sin(30) = 0.5');
    expect(find.text('0.5'), findsOneWidget);

    // What came before is where the buttons were, and goes on from there.
    final before = find.byTooltip('What you worked out before');
    await tester.tap(before);
    await tester.pumpAndSettle();
    expect(find.text('sin(30) = 0.5'), findsOneWidget);
    expect(find.text('More'), findsNothing);
    await tester.tap(find.text('40÷8 = 5'));
    await tester.pumpAndSettle();
    expect(find.text('Less'), findsOneWidget);
    expect(find.text('5'), findsNWidgets(2));
    await press(tester, ['+']);
    await tester.tap(before);
    await tester.pumpAndSettle();
    await tester.tap(find.text('12×3+√16 = 40'));
    await tester.pumpAndSettle();
    expect(find.text('5+40'), findsOneWidget);
    expect(find.text('= 45'), findsOneWidget);

    calculator.pageClosed(notebook);
    await tester.pumpAndSettle();
    expect(toPage, findsNothing);
  });

  testWidgetsWithDatabase(
    'goes on where it was, for the notebook touched last',
    (tester, db) async {
      await pump(tester, db);
      await press(tester, ['4', '×', '5']);
      await tester.tap(find.byTooltip('Close the calculator'));
      await tester.pumpAndSettle();
      expect(find.byType(FloatingWindow), findsNothing);
      await calculator.open();
      await tester.pumpAndSettle();
      expect(find.text('4×5'), findsOneWidget);

      final put = <String>[];
      final (left, right) = (Object(), Object());
      calculator
        ..pageTouched(left, (text) => put.add('left: $text'))
        ..pageTouched(right, (text) => put.add('right: $text'))
        ..insert()
        ..pageTouched(left, (text) => put.add('left: $text'))
        ..insert()
        ..pageClosed(left)
        ..insert();
      expect(put, ['right: 4×5 = 20', 'left: 4×5 = 20', 'right: 4×5 = 20']);
      await tester.pumpAndSettle();
    },
  );

  testWidgetsWithDatabase('its window stays where it was left', (
    tester,
    db,
  ) async {
    await pump(tester, db);
    Rect window() => tester.getRect(
      find.descendant(
        of: find.byType(FloatingWindow),
        matching: find.byWidgetPredicate(
          (widget) => widget is Material && widget.elevation == 6,
        ),
      ),
    );
    final first = window();
    await tester.drag(
      find.byTooltip('Drag to move the calculator'),
      const Offset(70, -200),
    );
    await tester.pumpAndSettle();
    final moved = window();
    expect(moved, rectMoreOrLessEquals(first.shift(const Offset(70, -200))));

    // With more buttons it's taller by them, and as before without them.
    final key = tester.getSize(find.widgetWithText(FilledButton, '7'));
    await press(tester, ['More']);
    expect(window().height, greaterThan(moved.height + 3 * key.height));
    expect(
      tester.getSize(find.widgetWithText(FilledButton, '7')).height,
      closeTo(key.height, 0.01),
    );
    await press(tester, ['Less']);
    expect(window().height, closeTo(moved.height, 0.01));

    // Also the next time the app starts.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpWidget(const SizedBox());
    await pump(tester, db);
    expect(window().topLeft.dx, closeTo(moved.left, 0.01));
    expect(window().topLeft.dy, closeTo(moved.top, 0.01));
  });

  testWidgetsWithDatabase('has room for all of its bar at its smallest', (
    tester,
    db,
  ) async {
    await pump(tester, db);
    calculator.pageTouched(Object(), (_) {});
    await tester.pumpAndSettle();
    final grip = find.byTooltip('Drag to move the calculator');
    final whole = tester.getSize(grip);
    await tester.drag(
      find.byTooltip('Drag to make the calculator bigger or smaller'),
      const Offset(-400, -400),
    );
    await tester.pumpAndSettle();
    final window = FloatingWindow.onScreen.single;
    expect(window.width, 240);
    expect(tester.getSize(grip), whole);
    expect(tester.getCenter(grip).dx, window.center.dx);
    expect(
      tester.getRect(find.byIcon(LucideIcons.history)).left - window.left,
      window.right - tester.getRect(find.byIcon(LucideIcons.x)).right,
    );
  });

  testWidgetsWithDatabase('all its buttons work on any screen', (
    tester,
    db,
  ) async {
    for (final size in const [
      Size(320, 480),
      Size(780, 340),
      Size(400, 860),
      Size(1280, 800),
    ]) {
      await pump(tester, db, size: size);
      await press(tester, [
        'C', 'More', 'ln', 'e', '( )', '×', '9', '−', '1', '.', '5', '=', //
      ]);
      expect(find.text('7.5'), findsOneWidget, reason: '$size');
      expect(tester.takeException(), isNull);
      final screen = Offset.zero & size;
      for (final tip in [
        'Copy the result',
        'Close the calculator',
        'Drag to move the calculator',
      ]) {
        final at = tester.getRect(find.byTooltip(tip));
        expect(screen.expandToInclude(at), screen, reason: '$tip on $size');
        expect(find.byTooltip(tip).hitTestable(), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgetsWithDatabase('copies the result', (tester, db) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pump(tester, db);
    await press(tester, ['6', '×', '7']);
    await tester.tap(find.byTooltip('Copy the result'));
    await tester.pumpAndSettle();
    expect(copied, '42');
    expect(find.text('Copied'), findsOneWidget);
  });

  testWidgetsWithDatabase('Back closes it if it was touched last', (
    tester,
    db,
  ) async {
    await pump(tester, db);
    expect(calculator.goBack(), isTrue);
    await tester.pumpAndSettle();
    expect(find.byType(FloatingWindow), findsNothing);
    expect(calculator.goBack(), isFalse);

    await calculator.open();
    await tester.pumpAndSettle();
    await tester.tap(find.text('The app'), warnIfMissed: false);
    expect(calculator.goBack(), isFalse);
    await press(tester, ['1']);
    expect(calculator.goBack(), isTrue);
  });

  testWidgetsWithDatabase('stays over every screen, and writes in the notebook '
      'that is open', (tester, db) async {
    await NotebookRepository(db).createNotebook('Biology');
    await pumpApp(tester, db);
    final close = find.byTooltip('Close the calculator');
    await openPart(tester, 'Calculator');
    expect(close, findsOneWidget);
    expect(find.byTooltip('Put it on the page'), findsNothing);
    await press(tester, ['2', '×', '3']);

    // This screen is so low that the calculator is over the notebook.
    await tester.drag(
      find.byTooltip('Drag to move the calculator'),
      const Offset(400, 0),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Biology'));
    await tester.pumpAndSettle();
    await readFiles(tester);
    await tester.pumpAndSettle();
    expect(find.byType(PageCanvas), findsWidgets);
    expect(find.text('= 6'), findsOneWidget);
    await tester.tap(find.byTooltip('Put it on the page'));
    await tester.pumpAndSettle();
    final editor = tester
        .element(find.byType(PageCanvas).first)
        .read<EditorViewModel>();
    expect(editor.selectedText?.content, '2×3 = 6');
    // Where it can be seen: beside the calculator.
    final page = tester.getRect(find.byType(PageCanvas).first);
    final frame = editor.selectedText!.bounds;
    final scale = page.width / editor.pages.first.width;
    final shown = Rect.fromLTWH(
      page.left + frame.left * scale,
      page.top + frame.top * scale,
      frame.width * scale,
      frame.height * scale,
    );
    expect(FloatingWindow.onScreen.single.overlaps(shown), isFalse);

    // Back closes it first, as it was touched last, then lets go of what it
    // wrote, and then closes the notebook.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(close, findsNothing);
    expect(editor.hasSelection, isTrue);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(PageCanvas), findsWidgets);
    expect(editor.hasSelection, isFalse);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(PageCanvas), findsNothing);
    // The notebook saves itself as it closes.
    final saved = await whileAppRuns(tester, db.select(db.pageTexts).get);
    expect(saved.single.content, '2×3 = 6');
  });
}
