import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/app_look.dart';
import 'package:lockin_z/domain/models/library.dart';
import 'package:lockin_z/domain/models/phone_backup.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/core/themes/app_theme.dart';
import 'package:lockin_z/ui/menu/app_part.dart';
import 'package:lockin_z/ui/menu/widgets/app_menu.dart';
import 'package:lockin_z/ui/menu/widgets/side_menu.dart';
import 'package:lockin_z/ui/settings/view_models/settings_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/app.dart';
import '../../helpers/database.dart';
import '../../helpers/fonts.dart';
import '../../helpers/phone_backups.dart';

const _phone = Size(412, 915);
const _tablet = Size(800, 1280);

/// One of 8.7 inches, on its side.
const _smallTablet = Size(1006, 601);

final _menu = find.byType(SideMenu);
final _back = find.byType(BackButton).hitTestable();

void _hold(WidgetTester tester, Size size) {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _open(WidgetTester tester, AppDatabase db, Size size) async {
  _hold(tester, size);
  await pumpApp(tester, db);
}

Future<void> _tap(WidgetTester tester, Finder what) async {
  await tester.tap(what);
  await tester.pumpAndSettle();
}

/// The page on top that has [title] in its bar.
Finder _page(String title) => find.widgetWithText(AppBar, title).hitTestable();

GoRouter _router(WidgetTester tester) =>
    GoRouter.of(tester.element(find.byType(Scaffold).first));

/// The part that the menu on top says the user is in.
AppPart _marked(WidgetTester tester) =>
    tester.widget<SideMenu>(_menu.hitTestable()).here;

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(loadRealFonts);

  testWidgetsWithDatabase('is at the side on tablets, and phones have ☰', (
    tester,
    db,
  ) async {
    for (final (size, atSide) in [
      (_tablet, true),
      (_tablet.flipped, true),
      (_smallTablet, true),
      (_phone, false),
      (_phone.flipped, false),
      // Half of a tablet that shows two apps.
      (const Size(390, 1280), false),
    ]) {
      await _open(tester, db, size);
      expect(_menu, atSide ? findsOneWidget : findsNothing, reason: '$size');
      expect(
        find.byTooltip('Menu'),
        atSide ? findsNothing : findsOneWidget,
        reason: '$size',
      );
      expect(_page('LockIn Z'), findsOneWidget);
      await _close(tester);
    }
  });

  testWidgetsWithDatabase('leads to every part from every other, in one tap', (
    tester,
    db,
  ) async {
    await _open(tester, db, _tablet);
    const titles = {
      AppPart.calendar: 'Calendar',
      AppPart.schedule: 'Class schedule',
      AppPart.flashcards: 'Flashcards',
      AppPart.statistics: 'Statistics',
      AppPart.friends: 'Study with friends',
      AppPart.recentlyDeleted: 'Recently deleted',
      AppPart.settings: 'Settings',
      AppPart.help: 'Help and feedback',
      AppPart.notebooks: 'LockIn Z',
    };
    expect(_marked(tester), AppPart.notebooks);
    for (final MapEntry(key: part, value: title) in titles.entries) {
      await _tap(tester, inSideMenu(part).hitTestable());
      expect(_page(title), findsOneWidget, reason: '$part');
      expect(_marked(tester), part);
      // The menu leads everywhere, so there's nothing to go back from.
      expect(_back, findsNothing, reason: '$part');
    }

    // These two open over the page that shows.
    await _tap(tester, inSideMenu(AppPart.settings).hitTestable());
    await _tap(tester, inSideMenu(AppPart.timer).hitTestable());
    expect(find.text('Study timer'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await _tap(tester, inSideMenu(AppPart.calculator).hitTestable());
    expect(find.byTooltip('Close the calculator'), findsOneWidget);
    expect(_page('Settings'), findsOneWidget);
    expect(_marked(tester), AppPart.settings);
    await _close(tester);
  });

  testWidgetsWithDatabase('a page of Settings leads back to Settings', (
    tester,
    db,
  ) async {
    await _open(tester, db, _tablet);
    await openSetting(tester, 'Appearance');
    expect(_page('Appearance'), findsOneWidget);
    expect(_marked(tester), AppPart.settings);
    await _tap(tester, _back);
    expect(_page('Settings'), findsOneWidget);
    expect(_back, findsNothing);

    // So does the menu.
    await _tap(tester, find.text('Appearance'));
    expect(_page('Appearance'), findsOneWidget);
    await _tap(tester, inSideMenu(AppPart.settings).hitTestable());
    expect(_page('Settings'), findsOneWidget);
    expect(_router(tester).state.uri.path, Routes.settingsPath);

    // Phones have an arrow on both.
    tester.view.physicalSize = _phone;
    await tester.pumpAndSettle();
    expect(_back, findsOneWidget);
    await _tap(tester, _back);
    expect(_page('LockIn Z'), findsOneWidget);
    await _close(tester);
  });

  testWidgetsWithDatabase('Notebooks leaves a folder and a search', (
    tester,
    db,
  ) async {
    final notebooks = NotebookRepository(db);
    final inside = await notebooks.createNotebook('Cells');
    await notebooks.createNotebook('Poems');
    await SettingsRepository(db).setLibrary(
      const Library()
          .withFolder(
            Folder(id: 'bio', name: 'Biology', createdAt: DateTime(2026)),
          )
          .withNotebookIn(inside.id, 'bio'),
    );
    await _open(tester, db, _tablet);
    await _tap(tester, find.text('Biology'));
    expect(find.text('Cells'), findsOneWidget);
    expect(find.text('Poems'), findsNothing);
    await _tap(tester, inSideMenu(AppPart.notebooks));
    expect(find.text('Poems'), findsOneWidget);
    expect(_page('LockIn Z'), findsOneWidget);

    await _tap(tester, find.byTooltip('Search'));
    await tester.enterText(find.byType(TextField), 'poe');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Biology'), findsNothing);
    await _tap(tester, inSideMenu(AppPart.notebooks));
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Biology'), findsOneWidget);
    await _close(tester);
  });

  testWidgetsWithDatabase('a notebook has the screen to itself, and so has '
      'what opens over it', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await _open(tester, db, _tablet);
    _router(tester).go(Routes.notebook(notebook.id));
    await tester.pumpAndSettle();
    expect(_menu.hitTestable(), findsNothing);
    expect(_page('Biology'), findsOneWidget);

    // As a reminder does.
    _router(tester).push<void>(Routes.plannerPath).ignore();
    await tester.pumpAndSettle();
    expect(_page('Calendar'), findsOneWidget);
    expect(_menu.hitTestable(), findsNothing);
    await _tap(tester, _back);
    expect(_page('Biology'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(_menu.hitTestable(), findsOneWidget);
    await _close(tester);
  });

  testWidgetsWithDatabase('is not beside a page that asks something at the '
      'first start', (tester, db) async {
    await _open(tester, db, _tablet);
    for (final path in [Routes.driveBackupPath, Routes.phoneRestorePath]) {
      _router(tester).push<void>(path).ignore();
      await tester.pumpAndSettle();
      expect(_menu.hitTestable(), findsNothing, reason: path);
      expect(_back, findsOneWidget, reason: path);
      await _tap(tester, _back);
      expect(_menu.hitTestable(), findsOneWidget);
    }
    await _close(tester);
  });

  testWidgetsWithDatabase(
    'stays where it is while the page beside it changes',
    (tester, db) async {
      await _open(tester, db, _tablet);
      Finder itemOf(AppPart part) =>
          find.ancestor(of: inSideMenu(part), matching: find.byType(InkWell));
      final places = {
        for (final part in AppPart.values) part: tester.getRect(itemOf(part)),
      };
      double fadedIn(Finder page) => tester
          .widgetList<FadeTransition>(
            find.ancestor(of: page, matching: find.byType(FadeTransition)),
          )
          .fold(1, (shown, fade) => shown * fade.opacity.value);

      await tester.tap(inSideMenu(AppPart.flashcards));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      // The new menu is over the old one, and all there from the start.
      for (final MapEntry(key: part, value: place) in places.entries) {
        final items = itemOf(part);
        expect(items, findsNWidgets(2));
        for (var i = 0; i < 2; i++) {
          expect(tester.getRect(items.at(i)), place, reason: '$part');
        }
        expect(fadedIn(items.last), 1);
      }
      final title = find.widgetWithText(AppBar, 'Flashcards');
      expect(fadedIn(title), inExclusiveRange(0, 1));
      expect(tester.getTopLeft(title).dx, tester.getRect(_menu.last).right);
      await tester.pumpAndSettle();
      expect(fadedIn(title), 1);
      await _close(tester);
    },
  );

  testWidgetsWithDatabase('goes along with its page when that is swiped to go '
      'back', (tester, db) async {
    await _open(tester, db, _tablet);
    await _tap(tester, inSideMenu(AppPart.settings));
    Future<void> swipe(String step, [double? progress]) async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        SystemChannels.backGesture.name,
        SystemChannels.backGesture.codec.encodeMethodCall(
          MethodCall(
            step,
            progress == null
                ? null
                : {
                    'touchOffset': [5.0, 400.0],
                    'progress': progress,
                    'swipeEdge': 0,
                  },
          ),
        ),
        (_) {},
      );
      await tester.pump();
    }

    for (final (end, part) in [
      ('cancelBackGesture', AppPart.settings),
      ('commitBackGesture', AppPart.notebooks),
    ]) {
      await swipe('startBackGesture', 0);
      await swipe('updateBackGestureProgress', 0.5);
      // Its left edge follows the finger, and the page before it shows.
      expect(_menu, findsNWidgets(2));
      expect(tester.getTopLeft(_menu.last).dx, greaterThan(1));
      await swipe(end);
      await tester.pumpAndSettle();
      expect(_marked(tester), part);
      expect(tester.getTopLeft(_menu.hitTestable()), Offset.zero);
    }
    await _close(tester);
  });

  testWidgetsWithDatabase('comes and goes with the size of the window', (
    tester,
    db,
  ) async {
    // As a phone that folds open.
    await _open(tester, db, _phone);
    await _tap(tester, find.byTooltip('Menu'));
    expect(find.byType(AppMenu), findsOneWidget);
    tester.view.physicalSize = _tablet;
    await tester.pumpAndSettle();
    expect(find.byType(AppMenu), findsNothing);
    expect(_menu, findsOneWidget);
    // Nothing is left open for Back to close.
    expect(await tester.binding.handlePopRoute(), isFalse);

    // What the user does on a page stays.
    await _tap(tester, inSideMenu(AppPart.help));
    await tester.enterText(find.byType(TextField), 'eraser');
    await tester.pumpAndSettle();
    for (final (size, atSide) in [(_phone, false), (_tablet, true)]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(_menu.hitTestable(), atSide ? findsOneWidget : findsNothing);
      expect(_back, atSide ? findsNothing : findsOneWidget);
      expect(find.widgetWithText(TextField, 'eraser'), findsOneWidget);
    }
    await _close(tester);
  });

  testWidgetsWithDatabase('leaves the page the rest of the screen', (
    tester,
    db,
  ) async {
    tester.view
      ..padding = const FakeViewPadding(top: 24, bottom: 48)
      ..viewPadding = const FakeViewPadding(top: 24, bottom: 48);
    await _open(tester, db, _tablet);
    final menu = tester.getRect(_menu);
    expect(menu, const Rect.fromLTRB(0, 0, 80, 1280));
    expect(
      tester.getRect(find.byType(Scaffold)),
      const Rect.fromLTRB(80, 0, 800, 1280),
    );
    // Under the clock, and over the phone's own buttons.
    expect(tester.getRect(inSideMenu(AppPart.notebooks)).top, greaterThan(24));
    final help = tester.getRect(inSideMenu(AppPart.help));
    expect(help.bottom, lessThan(1232));

    // Nothing in it moves when the keyboard opens.
    tester.view
      ..viewInsets = const FakeViewPadding(bottom: 400)
      ..padding = const FakeViewPadding(top: 24);
    await tester.pumpAndSettle();
    expect(tester.getRect(inSideMenu(AppPart.help)), help);
    await _close(tester);
  });

  group('shows', () {
    final backups = FakePhoneBackups();

    Future<void> pump(
      WidgetTester tester, {
      Size size = _tablet,
      double words = 1,
      EdgeInsets bars = const EdgeInsets.only(top: 24, bottom: 48),
      Brightness brightness = Brightness.light,
    }) async {
      _hold(tester, size);
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => SettingsViewModel(phoneBackupRepository: backups),
          child: MaterialApp(
            theme: AppTheme.of(const AppLook(), brightness),
            home: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  padding: bars,
                  viewPadding: bars,
                  textScaler: TextScaler.linear(words),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Builder(
                      builder: (context) => SizedBox(
                        width: SideMenu.widthIn(context),
                        child: SideMenu(here: AppPart.calendar, onHere: () {}),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    for (final (tablet, size) in [
      ('a tablet', _tablet),
      ('a tablet on its side', _tablet.flipped),
      ('a small tablet on its side', _smallTablet),
    ]) {
      testWidgets('all of its parts whole on $tablet, with big words too', (
        tester,
      ) async {
        for (final words in [1.0, 1.15, 1.3, 2.0]) {
          await pump(tester, size: size, words: words);
          expect(tester.takeException(), isNull);
          final menu = tester.getRect(_menu);
          Rect? above;
          for (final part in AppPart.values) {
            final name = inSideMenu(part);
            await tester.ensureVisible(name);
            final all = tester.getRect(
              find.ancestor(of: name, matching: find.byType(InkWell)),
            );
            final reason = '${part.shortLabel}, words $words, $all';
            // Big enough for a finger, and none of them over another.
            expect(all.height, greaterThanOrEqualTo(44), reason: reason);
            expect(all.width, greaterThanOrEqualTo(64), reason: reason);
            final text = tester.getRect(name);
            expect(text.width, lessThanOrEqualTo(all.width), reason: reason);
            expect(
              all.expandToInclude(text).bottom,
              lessThanOrEqualTo(all.bottom),
              reason: reason,
            );
            expect(
              tester
                  .renderObject<RenderBox>(name)
                  .getMaxIntrinsicWidth(double.infinity),
              lessThanOrEqualTo(all.width),
              reason: reason,
            );
            if (words == 1) {
              // In view at once, in this order.
              expect(name.hitTestable(), findsOneWidget, reason: reason);
              expect(all.top, greaterThan((above?.bottom ?? 24) - 0.01));
              expect(all.bottom, lessThan(menu.bottom - 48 + 0.01));
              above = all;
            }
          }
        }
      });
    }

    testWidgets('the ones that are rarely needed at the bottom', (
      tester,
    ) async {
      await pump(tester);
      Rect rectOf(AppPart part) => tester.getRect(
        find.ancestor(of: inSideMenu(part), matching: find.byType(InkWell)),
      );
      expect(rectOf(AppPart.help).bottom, 1280 - 48 - 8);
      expect(
        rectOf(AppPart.recentlyDeleted).top - rectOf(AppPart.calculator).bottom,
        greaterThan(100),
      );
    });

    testWidgets('where the user is, and the whole names to who hears them', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pump(tester);
      for (final part in AppPart.values) {
        expect(
          tester.getSemantics(inSideMenu(part)),
          isSemantics(
            label: part.label,
            isButton: true,
            isSelected: part == AppPart.calendar,
            hasSelectedState: true,
            hasTapAction: true,
          ),
          reason: part.label,
        );
      }
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      for (final brightness in Brightness.values) {
        await pump(tester, brightness: brightness);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }
      semantics.dispose();
    });

    testWidgets('that the last backup failed', (tester) async {
      final semantics = tester.ensureSemantics();
      backups.current = const PhoneBackupStatus(isOn: true);
      await pump(tester);
      final dot = find.descendant(
        of: find.byType(Badge),
        matching: find.byType(DecoratedBox),
      );
      expect(dot, findsNothing);

      backups.current = const PhoneBackupStatus(
        isOn: true,
        problem: PhoneBackupProblem.full,
      );
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(inSideMenu(AppPart.settings)).label,
        "Settings\nThe last backup didn't work",
      );
      final marked = tester
          .widgetList<Badge>(find.byType(Badge))
          .where((badge) => badge.isLabelVisible);
      expect(marked, hasLength(1));
      semantics.dispose();
    });
  });
}
