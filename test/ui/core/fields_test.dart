import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/app_look.dart';
import 'package:lockin_z/ui/core/form_buttons.dart';
import 'package:lockin_z/ui/core/name_field.dart';
import 'package:lockin_z/ui/core/pick_field.dart';
import 'package:lockin_z/ui/core/problem_text.dart';
import 'package:lockin_z/ui/core/themes/app_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fonts.dart';

void main() {
  setUpAll(loadRealFonts);

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    double width = 320,
    double words = 1,
    ThemeData? theme,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(words)),
          child: Scaffold(
            body: Center(
              child: SizedBox(width: width, child: child),
            ),
          ),
        ),
      ),
    ),
  );

  test('a name has to be there, and be its own', () {
    expect(nameProblem(''), 'Type a name.');
    expect(nameProblem(' \n '), 'Type a name.');
    expect(nameProblem('Math'), isNull);
    expect(nameProblem('Math', others: ['Biology']), isNull);
    expect(
      nameProblem(' mATH ', others: ['Biology', ' Math']),
      'You already have "Math".',
    );
  });

  group('a field to pick in', () {
    testWidgets('is one button that says what it is and has', (tester) async {
      final semantics = tester.ensureSemantics();
      var taps = 0;
      var cleared = 0;
      await pump(
        tester,
        PickField(
          label: 'Ends',
          text: '3:00 PM',
          onTap: () => taps++,
          onClear: () => cleared++,
          clearLabel: 'No end',
        ),
      );
      final field = tester.getSemantics(find.text('3:00 PM'));
      expect(field.label, contains('Ends'));
      expect(field.label, contains('3:00 PM'));
      expect(field.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      expect(field.getSemanticsData().flagsCollection.isButton, isTrue);
      // The ✕ is a button of its own, big enough for a finger.
      expect(find.byTooltip('No end'), findsOneWidget);
      expect(
        tester.getSize(find.byTooltip('No end')).shortestSide,
        greaterThanOrEqualTo(48),
      );
      await tester.tap(find.text('3:00 PM'));
      await tester.tap(find.byTooltip('No end'));
      expect((taps, cleared), (1, 1));
      semantics.dispose();
    });

    testWidgets('says what is wrong in plain words, with a red line', (
      tester,
    ) async {
      for (final theme in [
        AppTheme.light,
        AppTheme.of(const AppLook(), Brightness.dark),
      ]) {
        await pump(
          tester,
          PickField(
            label: 'Ends',
            text: '3:00 AM',
            helper: 'The next day',
            problem: "That's before it starts.",
            onTap: () {},
          ),
          theme: theme,
        );
        await tester.pumpAndSettle();
        expect(find.text('The next day'), findsNothing);
        final words = tester.widget<Text>(
          find.text("That's before it starts."),
        );
        expect(words.style!.color, theme.colorScheme.onSurface);
        final icon = tester.widget<Icon>(
          find.descendant(
            of: find.byType(ProblemText),
            matching: find.byType(Icon),
          ),
        );
        expect(icon.color, theme.colorScheme.error);
        // The label too: color is only for the line and the sign.
        final label = tester.renderObject<RenderBox>(find.text('Ends'));
        expect(label, isNotNull);
        expect(
          DefaultTextStyle.of(tester.element(find.text('Ends'))).style.color,
          isNot(theme.colorScheme.error),
        );
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets("can't be tapped when there's nothing to pick", (tester) async {
      await pump(
        tester,
        const PickField(label: 'Ends', text: 'No end', onTap: null),
      );
      expect(tester.widget<InkWell>(find.byType(InkWell)).onTap, isNull);
    });
  });

  testWidgets('a form has Delete across from Save, or over it', (tester) async {
    // As wide as a small phone, with words as they are and the biggest.
    for (final (words, isBeside) in [(1.0, true), (1.3, true), (2.0, false)]) {
      await pump(
        tester,
        FormButtons(onSave: () {}, onDelete: () {}),
        width: 312,
        words: words,
      );
      expect(tester.takeException(), isNull);
      final form = tester.getRect(find.byType(FormButtons));
      final delete = tester.getRect(find.byType(TextButton).first);
      final save = tester.getRect(find.byType(FilledButton));
      expect(save.right, form.right);
      if (isBeside) {
        // It has no frame, so it's what's in it that starts there.
        expect(tester.getRect(find.byIcon(LucideIcons.trash2)).left, form.left);
        expect(delete.center.dy, save.center.dy);
      } else {
        expect(delete.top, greaterThanOrEqualTo(save.bottom));
        expect(delete.right, lessThanOrEqualTo(form.right));
      }
    }
    // Something new has nothing to delete; Save stays at the end.
    await pump(tester, FormButtons(onSave: () {}, saveLabel: 'Add'));
    expect(find.text('Delete'), findsNothing);
    expect(
      tester.getRect(find.byType(FilledButton)).right,
      tester.getRect(find.byType(FormButtons)).right,
    );
  });
}
