import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/ai_repository.dart';
import 'package:lockin_z/data/repositories/plan_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/app_lock.dart';
import 'package:lockin_z/domain/models/phone_backup.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/ai/widgets/ai_usage_screen.dart';
import 'package:lockin_z/ui/app_lock/view_models/app_lock_view_model.dart';
import 'package:lockin_z/ui/notebooks/widgets/app_menu.dart';
import 'package:lockin_z/ui/settings/view_models/settings_view_model.dart';
import 'package:lockin_z/ui/settings/widgets/settings_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/app.dart';
import '../../helpers/database.dart';
import '../../helpers/fonts.dart';
import '../../helpers/phone_backups.dart';
import '../../helpers/phone_lock.dart';

void main() {
  setUpAll(loadRealFonts);

  Finder title(String name) => find.widgetWithText(AppBar, name);

  void usePhone(WidgetTester tester, {double height = 780}) {
    tester.view
      ..physicalSize = Size(360, height)
      ..padding = const FakeViewPadding(top: 32, bottom: 48)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> goBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  testWidgetsWithDatabase('leads to every setting, and Back to Settings', (
    tester,
    db,
  ) async {
    usePhone(tester);
    await pumpApp(tester, db, showAiCosts: true);
    for (final page in ['Appearance', 'Backup', 'AI usage']) {
      await openSetting(tester, page);
      expect(title(page), findsOneWidget, reason: page);
      await goBack(tester);
      expect(title('Settings'), findsOneWidget, reason: 'after $page');
      await goBack(tester);
      expect(find.byType(SettingsScreen), findsNothing);
      expect(find.byTooltip('Menu'), findsOneWidget);
    }
    // Storage adds up real files, which never ends in a test.
    await openPart(tester, 'Settings');
    await tester.scrollUntilVisible(find.text('Storage'), 100);
    await tester.tap(find.text('Storage'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(title('Storage'), findsOneWidget);
    await goBack(tester);
    expect(title('Settings'), findsOneWidget);
    await goBack(tester);
    // What's quickly set opens over it.
    for (final sheet in [
      'Writing and gestures',
      'Home screen widgets',
      'Alarms',
      'Flashcard reminder',
      'App lock',
    ]) {
      await openSetting(tester, sheet);
      expect(find.byType(BottomSheet), findsOneWidget, reason: sheet);
      expect(find.text(sheet), findsNWidgets(2), reason: sheet);
      await goBack(tester);
      expect(find.byType(BottomSheet), findsNothing);
      await goBack(tester);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgetsWithDatabase('only the developer sees what the AI costs', (
    tester,
    db,
  ) async {
    usePhone(tester, height: 1400);
    await pumpApp(tester, db);
    await openPart(tester, 'Settings');
    expect(find.text('Storage'), findsOneWidget);
    expect(find.text('AI usage'), findsNothing);
    // Without plans there's nothing to put under it.
    expect(find.text('Study tools'), findsNothing);

    // Nor is there another way to it.
    GoRouter.of(tester.element(find.text('Storage'))).go(Routes.aiPath);
    await tester.pumpAndSettle();
    expect(find.byType(AiUsageScreen), findsNothing);
    expect(title('Settings'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  test('a build is nobody\'s own copy unless told so', () {
    expect(showsAiCosts, isFalse);
  });

  testWidgetsWithDatabase('the menu has only the parts of the app, all in '
      'view on a phone', (tester, db) async {
    usePhone(tester);
    await pumpApp(tester, db);
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    final rows = find.descendant(
      of: find.byType(AppMenu),
      matching: find.byType(ListTile),
    );
    expect(
      [
        for (final row in tester.widgetList<ListTile>(rows))
          (row.title! as Text).data,
      ],
      [
        'Notebooks',
        'Calendar',
        'Class schedule',
        'Flashcards',
        'Study timer',
        'Statistics',
        'Study with friends',
        'Calculator',
        'Recently deleted',
        'Settings',
        'Help and feedback',
      ],
    );
    expect(rows.hitTestable(), findsNWidgets(11));
    expect(tester.getRect(rows.last).bottom, lessThanOrEqualTo(780 - 48));
  });

  group('says how', () {
    late FakePhoneBackups backups;
    late FakePhoneLock phoneLock;

    setUp(() {
      backups = FakePhoneBackups();
      phoneLock = FakePhoneLock();
    });

    Future<void> pump(
      WidgetTester tester,
      AppDatabase db, {
      AppLock lock = const AppLock(),
    }) async {
      // All of it is in view.
      usePhone(tester, height: 1400);
      final settings = SettingsRepository(db);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => PlanRepository(settings)),
            Provider(create: (_) => AiRepository(settings)),
            ChangeNotifierProvider(
              create: (_) => AppLockViewModel(
                settingsRepository: settings,
                phoneLock: phoneLock,
                lock: lock,
              ),
            ),
            ChangeNotifierProvider(
              create: (_) => SettingsViewModel(phoneBackupRepository: backups),
            ),
          ],
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgetsWithDatabase('the last backup went, as soon as it is known', (
      tester,
      db,
    ) async {
      final semantics = tester.ensureSemantics();
      const works = 'Copies on this phone and in Google Drive';
      const fails = "The last backup didn't work. Tap to see why.";
      await pump(tester, db);
      expect(find.text(works), findsOneWidget);
      expect(find.byIcon(LucideIcons.triangleAlert), findsNothing);

      backups.current = const PhoneBackupStatus(
        isOn: true,
        problem: PhoneBackupProblem.full,
      );
      await tester.pumpAndSettle();
      expect(find.text(fails), findsOneWidget);
      expect(find.byIcon(LucideIcons.triangleAlert), findsOneWidget);
      // In words too, for those who don't see the sign.
      final row = tester.getSemantics(find.text(fails));
      expect(row.label, 'Backup\n$fails');
      expect(row.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);

      // It doesn't matter once the user turned them off.
      backups.current = const PhoneBackupStatus(
        isOn: false,
        problem: PhoneBackupProblem.full,
      );
      await tester.pumpAndSettle();
      expect(find.text(works), findsOneWidget);
      semantics.dispose();
    });

    testWidgetsWithDatabase('the app is locked', (tester, db) async {
      for (final (lock, text) in [
        (const AppLock(), 'Off'),
        (
          const AppLock(isOn: true, after: Duration.zero),
          'On, as soon as you leave the app',
        ),
        (const AppLock(isOn: true), 'On, 1 minute after you leave the app'),
        (
          const AppLock(isOn: true, after: Duration(minutes: 5)),
          'On, 5 minutes after you leave the app',
        ),
      ]) {
        await pump(tester, db, lock: lock);
        expect(find.text(text), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgetsWithDatabase("nothing of a lock where there can't be one", (
      tester,
      db,
    ) async {
      phoneLock = FakePhoneLock(isSupported: false);
      await pump(tester, db);
      expect(find.text('Storage'), findsOneWidget);
      expect(find.text('App lock'), findsNothing);
    });
  });
}
