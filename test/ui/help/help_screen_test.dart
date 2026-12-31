import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/domain/models/help_topics.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/bin/widgets/bin_screen.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:lockin_z/ui/help/widgets/help_screen.dart';
import 'package:lockin_z/ui/help/widgets/report_screen.dart';
import 'package:lockin_z/ui/menu/app_part.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../../helpers/app.dart';
import '../../helpers/database.dart';

/// Remembers the websites opened, instead of opening them.
class _FakeBrowser extends UrlLauncherPlatform {
  final opened = <String>[];

  /// Whether there's a browser on the phone.
  bool isThere = true;

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    if (isThere) opened.add(url);
    return isThere;
  }
}

void main() {
  late _FakeBrowser browser;

  setUp(() => UrlLauncherPlatform.instance = browser = _FakeBrowser());

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.pumpAndSettle();
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, AppDatabase db) async {
    await pumpApp(tester, db);
    GoRouter.of(tester.element(find.byType(Scaffold).first))
        .go(Routes.helpPath);
    await tester.pumpAndSettle();
  }

  Future<void> search(WidgetTester tester, String words) async {
    await tester.enterText(find.byType(TextField), words);
    await tester.pumpAndSettle();
  }

  testWidgetsWithDatabase('the menu leads to help, and that to telling a '
      'problem', (tester, db) async {
    await pumpApp(tester, db);
    await openPart(tester, 'Help and feedback');
    expect(find.byType(HelpScreen), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Send feedback'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tap(tester, find.text('Send feedback'));
    expect(find.byType(ReportScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ReportScreen), findsNothing);
    expect(find.byType(HelpScreen), findsOneWidget);
  });

  testWidgetsWithDatabase('groups open to their topics, and those to steps', (
    tester,
    db,
  ) async {
    await open(tester, db);
    final list = find.byType(Scrollable).first;
    for (final group in helpGroups) {
      await tester.scrollUntilVisible(
        // The menu beside it has some of the same names.
        find.descendant(
          of: find.byType(HelpScreen),
          matching: find.text(group.title),
        ),
        100,
        scrollable: list,
      );
    }
    await tester.fling(list, const Offset(0, 2000), 2000);
    await tester.pumpAndSettle();
    expect(find.text('Write small on a phone'), findsNothing);

    await tap(tester, find.text('Writing and drawing'));
    await tap(tester, find.text('Write small on a phone'));

    // The names of buttons stand out, without their stars.
    final step = tester.widget<RichText>(
      find.descendant(
        of: find.byType(HelpStep).first,
        matching: find.byType(RichText),
      ),
    );
    expect(step.text.toPlainText(), isNot(contains('*')));
    expect(step.text.toPlainText(), contains('Zoom window'));
    var bold = '';
    step.text.visitChildren((span) {
      if (span is TextSpan && span.style?.fontWeight == FontWeight.w600) {
        bold += span.text!;
      }
      return true;
    });
    expect(bold, contains('Zoom window'));

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HelpStep), findsNothing);
    expect(find.byType(HelpScreen), findsOneWidget);
  });

  testWidgetsWithDatabase('opens the notebook to try things in, also when it '
      'was deleted', (tester, db) async {
    final notebooks = NotebookRepository(db);
    Future<String> openIt() async {
      await open(tester, db);
      await search(tester, 'practice');
      await tap(tester, find.text('Try things out first'));
      await tap(tester, find.text('Open Getting started'));
      expect(find.widgetWithText(AppBar, 'Getting started'), findsOneWidget);
      expect(find.byType(PageCanvas), findsWidgets);
      final id = GoRouter.of(tester.element(find.byType(PageCanvas).first))
          .state
          .pathParameters['id']!;
      // Back leads to where it was opened.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(HelpScreen), findsOneWidget);
      return id;
    }

    final first = await openIt();
    expect(await openIt(), first);
    await notebooks.moveToBin(first);
    expect(await openIt(), isNot(first));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgetsWithDatabase('a search finds topics, and says if there are none', (
    tester,
    db,
  ) async {
    await open(tester, db);

    await search(tester, 'how do I set an alarm');
    expect(find.text('Writing and drawing'), findsNothing);
    expect(
      find.text('An alarm or reminder came late, or not at all'),
      findsOneWidget,
    );

    await search(tester, 'qwxz');
    expect(find.text('Nothing found'), findsOneWidget);
    // There's still somewhere to go.
    expect(find.text('Send feedback'), findsOneWidget);

    await tap(tester, find.byTooltip('Clear'));
    expect(find.text('Nothing found'), findsNothing);
    expect(find.text('Writing and drawing'), findsOneWidget);
    expect(find.byTooltip('Clear'), findsNothing);
  });

  testWidgetsWithDatabase('a topic opens the part of the app it is about', (
    tester,
    db,
  ) async {
    await open(tester, db);
    await search(tester, 'deleted notebook');
    await tap(tester, find.text('Bring back a deleted notebook'));
    await tap(tester, find.text('Open Recently deleted'));
    expect(find.byType(BinScreen), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(BinScreen), findsNothing);
    // The sheet is gone, and what was looked for still there.
    expect(find.byType(HelpStep), findsNothing);
    expect(find.text('Bring back a deleted notebook'), findsOneWidget);
    // The database lets go of that screen's lists a moment later.
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgetsWithDatabase('a topic that did not help leads to a report', (
    tester,
    db,
  ) async {
    await open(tester, db);
    await search(tester, 'no sound in a recording');
    await tap(tester, find.text('A recording has no sound'));
    await tap(tester, find.text('Send feedback').last);
    expect(find.byType(ReportScreen), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tap(tester, find.text('Send feedback'));
    expect(find.byType(ReportScreen), findsOneWidget);
  });

  testWidgetsWithDatabase('it speaks of the device it is on', (
    tester,
    db,
  ) async {
    tester.view
      ..physicalSize = const Size(1280, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester, db);
    await search(tester, 'storage full');
    // Its menu is always there, and phones have to open it.
    await tap(tester, find.text('Free up space on your tablet'));
    expect(find.textContaining('Tap Settings → Storage'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    tester.view.physicalSize = const Size(400, 800);
    await tester.pumpAndSettle();
    await tap(tester, find.text('Free up space on your phone'));
    expect(find.textContaining('Tap ☰ → Settings → Storage'), findsOneWidget);
    expect(find.textContaining('{device}'), findsNothing);
  });

  test('it calls the parts of the app what the menu beside it does', () {
    for (final (text, beside) in const [
      ('Tap ☰ → *Recently deleted*. It waits.', 'Tap *Deleted*. It waits.'),
      ('Tap ☰ → *Settings* → *Storage*.', 'Tap *Settings* → *Storage*.'),
      ('tap ☰, then *Calculator*. *More* has', 'tap *Calculator*. *More* has'),
    ]) {
      expect(besideMenuWords(text), beside);
    }

    // Wherever a topic leads through the menu.
    final names = [for (final part in AppPart.values) part.label];
    var count = 0;
    for (final group in helpGroups) {
      for (final step in group.topics.expand((topic) => topic.steps)) {
        for (final path in RegExp(r'☰[^*]*\*([^*]+)\*').allMatches(step)) {
          expect(names, contains(path[1]), reason: step);
          count++;
        }
        expect(besideMenuWords(step), isNot(contains('☰')));
      }
    }
    expect(count, greaterThan(15));
  });

  testWidgetsWithDatabase(
    'the version, licenses and privacy policy are there',
    (tester, db) async {
      await open(tester, db);
      await tester.scrollUntilVisible(
        find.text('Privacy policy'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('LockIn Z 1.0.0 (2001)'), findsOneWidget);

      await tap(tester, find.text('Privacy policy'));
      expect(browser.opened, [
        'https://qwerty7605.github.io/LockIn-Z/privacy.html',
      ]);

      browser.isThere = false;
      final onError = FlutterError.onError;
      FlutterError.onError = (_) {};
      await tap(tester, find.text('Privacy policy'));
      FlutterError.onError = onError;
      expect(find.text("Couldn't open your browser."), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // It turns until all of them are read, which a test never does.
      await tester.tap(find.text('Licenses'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(LicensePage), findsOneWidget);
    },
  );
}
