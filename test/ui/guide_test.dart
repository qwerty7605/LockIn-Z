import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/guide_part.dart';
import 'package:lockin_z/domain/models/planner_template.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:lockin_z/ui/menu/app_part.dart';
import 'package:lockin_z/ui/notebooks/widgets/notebook_card.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app.dart';
import '../helpers/database.dart';
import '../helpers/drive.dart';
import '../helpers/files.dart';
import '../helpers/fonts.dart';
import '../helpers/guide.dart';
import '../helpers/recording.dart';

const _phone = Size(412, 915);
const _tablet = Size(800, 1280);

Future<void> _open(
  WidgetTester tester,
  AppDatabase db, {
  Size size = _phone,
  bool isFirstTime = false,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpApp(
    tester,
    db,
    isFirstTime: isFirstTime,
    recordings: FakeRecordingParts().repository(db),
    googleAccount: FakeGoogleAccount(isAvailable: false),
  );
  if (!isFirstTime) return;
  await tester.tap(find.text('Continue'));
  await readFilesUntil(tester, () async => _next.evaluate().isNotEmpty);
  await tester.pumpAndSettle();
}

final _next = find.text('Next');

Future<void> _tap(WidgetTester tester, Finder what) async {
  await tester.tap(what);
  await tester.pumpAndSettle();
}

/// Closes the notebook that's open, which saves it.
Future<void> _leaveNotebook(WidgetTester tester) async {
  await tester.pageBack();
  await tester.pumpAndSettle();
}

/// Whether [what] is all there in what the guide lights now, or is all of it.
Future<void> _expectLit(WidgetTester tester, List<Finder> what) async {
  final lit = litByGuide(tester)!;
  for (final part in what) {
    final place = tester.getRect(part);
    expect(
      lit.inflate(0.1).expandToInclude(place),
      lit.inflate(0.1),
      reason: '$part at $place is not in $lit',
    );
  }
}

/// Goes through the four things in a notebook.
Future<void> _seeNotebook(WidgetTester tester) async {
  expect(find.text('1 of 4'), findsOneWidget);
  await _expectLit(tester, [
    find.byTooltip('Pen'),
    find.byTooltip('Add tools'),
  ]);
  await _tap(tester, _next);
  expect(find.text('2 of 4'), findsOneWidget);
  await _expectLit(tester, [find.byTooltip('Add tools')]);
  expect(litByGuide(tester)!.width, lessThan(70));
  await _tap(tester, _next);
  expect(find.text('3 of 4'), findsOneWidget);
  await _expectLit(tester, [find.byTooltip('Pages')]);
  await _tap(tester, _next);
  expect(find.text('4 of 4'), findsOneWidget);
  await _expectLit(tester, [
    for (final button in ['Web search', 'Record', 'Bookmarks', 'Undo'])
      find.byTooltip(button),
  ]);
  await _tap(tester, find.text('Done'));
  expect(litByGuide(tester), isNull);
}

void main() {
  setUpAll(loadRealFonts);

  for (final (device, size, menu) in [
    ('phones', _phone, [find.byTooltip('Menu')]),
    ('tablets', _tablet, AppPart.values.map(inSideMenu).toList()),
  ]) {
    testWidgetsWithDatabase('shows new people around the home screen, and the '
        'first notebook they open, once, on $device', (tester, db) async {
      await _open(tester, db, size: size, isFirstTime: true);

      expect(find.text('1 of 3'), findsOneWidget);
      await _expectLit(tester, [find.byType(FloatingActionButton)]);
      await _tap(tester, _next);
      expect(find.text('2 of 3'), findsOneWidget);
      await _expectLit(tester, menu);
      await _tap(tester, _next);
      expect(find.text('3 of 3'), findsOneWidget);
      expect(find.textContaining('for trying things out'), findsOneWidget);
      await _expectLit(tester, [find.byType(NotebookCard)]);
      // As it says.
      await tester.tapAt(litByGuide(tester)!.center);
      await tester.pumpAndSettle();
      expect(find.byType(PageCanvas), findsWidgets);
      expect(find.widgetWithText(AppBar, 'Getting started'), findsOneWidget);

      await _seeNotebook(tester);
      await _leaveNotebook(tester);
      expect(litByGuide(tester), isNull);
      await _tap(tester, find.byType(NotebookCard));
      expect(find.byType(PageCanvas), findsWidgets);
      expect(litByGuide(tester), isNull);
      await _leaveNotebook(tester);

      // Nor when the app opens again.
      await tester.pumpWidget(const SizedBox());
      await _open(tester, db, size: size);
      expect(find.byType(NotebookCard), findsOneWidget);
      expect(litByGuide(tester), isNull);
    });
  }

  testWidgetsWithDatabase('leaves people alone who skip it', (
    tester,
    db,
  ) async {
    await _open(tester, db, isFirstTime: true);
    await _tap(tester, find.text('Skip'));
    expect(litByGuide(tester), isNull);
    await _tap(tester, find.byType(NotebookCard));
    expect(find.byType(PageCanvas), findsWidgets);
    expect(litByGuide(tester), isNull);
    await _leaveNotebook(tester);
    expect(litByGuide(tester), isNull);
  });

  testWidgetsWithDatabase('does not show to those who had the app before', (
    tester,
    db,
  ) async {
    await NotebookRepository(db).createNotebook('Biology');
    await _open(tester, db);
    expect(litByGuide(tester), isNull);
    await _tap(tester, find.byType(NotebookCard));
    expect(litByGuide(tester), isNull);
    await _leaveNotebook(tester);
  });

  testWidgetsWithDatabase('shows again from help, with their own notebook', (
    tester,
    db,
  ) async {
    await NotebookRepository(db).createNotebook('Biology');
    await _open(tester, db);
    for (final start in [
      () => _tap(tester, find.text('Show me around')),
      () async {
        await tester.enterText(find.byType(TextField), 'tutorial');
        await tester.pumpAndSettle();
        await _tap(tester, find.text('See the guide again'));
        await _tap(tester, find.text('Open the guide'));
      },
    ]) {
      await openPart(tester, 'Help and feedback');
      await start();
      expect(find.text('1 of 3'), findsOneWidget);
      await _expectLit(tester, [find.byType(FloatingActionButton)]);
      await _tap(tester, _next);
      await _tap(tester, _next);
      expect(find.textContaining('Your notebooks are here'), findsOneWidget);
      await _expectLit(tester, [find.byType(NotebookCard)]);
      // It stays where it is.
      await _tap(tester, find.text('Done'));
      expect(litByGuide(tester), isNull);
      expect(find.byType(FloatingActionButton).hitTestable(), findsOneWidget);

      await _tap(tester, find.byType(NotebookCard));
      await _seeNotebook(tester);
      await _leaveNotebook(tester);
      expect(litByGuide(tester), isNull);
    }
  });

  testWidgetsWithDatabase('has nothing about notebooks where there are none', (
    tester,
    db,
  ) async {
    await _open(tester, db);
    await openPart(tester, 'Help and feedback');
    await _tap(tester, find.text('Show me around'));
    expect(find.text('1 of 2'), findsOneWidget);
    await _tap(tester, _next);
    await _tap(tester, find.text('Done'));
    expect(litByGuide(tester), isNull);
  });

  testWidgetsWithDatabase('a planner has other things to do with its pages', (
    tester,
    db,
  ) async {
    final settings = SettingsRepository(db);
    final planner = await NotebookRepository(db).createNotebook(
      'My planner',
      planner: PlannerTemplate.book(start: DateTime(2027, 1)),
    );
    await settings.startGuide();
    await settings.takeGuidePart(GuidePart.home);
    await _open(tester, db);
    GoRouter.of(tester.element(find.byType(Scaffold).first))
        .go(Routes.notebook(planner.id));
    await tester.pumpAndSettle();
    await _tap(tester, _next);
    await _tap(tester, _next);
    expect(find.text('3 of 4'), findsOneWidget);
    expect(find.textContaining('add a page'), findsNothing);
    expect(find.textContaining('go to another one'), findsOneWidget);
    await _tap(tester, find.text('Skip'));
    await _leaveNotebook(tester);
  });

  testWidgetsWithDatabase('says where web search is, also on a phone that has '
      'no room for it at the top', (tester, db) async {
    final settings = SettingsRepository(db);
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    for (final (size, atTop) in const [
      (Size(320, 640), false),
      (Size(360, 780), true),
      (_tablet, true),
    ]) {
      await settings.startGuide();
      await settings.takeGuidePart(GuidePart.home);
      await _open(tester, db, size: size);
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go(Routes.notebook(notebook.id));
      await tester.pumpAndSettle();
      while (_next.evaluate().isNotEmpty) {
        await _tap(tester, _next);
      }
      final web = find.byTooltip('Web search');
      expect(web, atTop ? findsOneWidget : findsNothing, reason: '$size');
      expect(
        find.textContaining(
          atTop
              ? 'Look something up on the web'
              : 'The three dots have the rest, such as web search',
        ),
        findsOneWidget,
        reason: '$size',
      );
      await _tap(tester, find.text('Done'));
      if (!atTop) {
        await _tap(tester, find.byTooltip('More options'));
        expect(find.text('Web search').hitTestable(), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
      await _leaveNotebook(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    }
  });

  testWidgetsWithDatabase('names only what is there', (tester, db) async {
    await NotebookRepository(db).createNotebook('Biology');
    await _open(tester, db);

    // Calendar, class schedule, flashcards, settings and help.
    await _tap(tester, find.byTooltip('Menu'));
    for (final part in [
      'Calendar',
      'Class schedule',
      'Flashcards',
      'Settings',
      'Help and feedback',
    ]) {
      expect(find.text(part), findsOneWidget, reason: part);
    }
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    // A notebook, a folder or a PDF.
    await _tap(tester, find.byType(FloatingActionButton));
    expect(find.text('New notebook'), findsOneWidget);
    expect(find.text('New folder'), findsOneWidget);
    expect(find.textContaining('PDF'), findsWidgets);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await _tap(tester, find.byType(NotebookCard));
    // The ruler, photos and the calculator.
    await _tap(tester, find.byTooltip('Add tools'));
    for (final tool in ['Ruler', 'Take a photo', 'Calculator']) {
      await tester.scrollUntilVisible(
        find.text(tool),
        100,
        scrollable: find.byType(Scrollable).last,
      );
    }
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    // Add a page, change the paper, see all pages.
    await _tap(tester, find.byTooltip('Pages'));
    for (final item in ['Add page', 'Paper', 'All pages', 'Go to page']) {
      expect(find.text(item).hitTestable(), findsOneWidget, reason: item);
    }
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await _tap(tester, find.byTooltip('More options'));
    expect(find.text('Share').hitTestable(), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await _leaveNotebook(tester);
  });
}
