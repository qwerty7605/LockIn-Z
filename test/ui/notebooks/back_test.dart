import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/menu/widgets/app_menu.dart';
import 'package:lockin_z/ui/menu/widgets/side_menu.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/app.dart';
import '../../helpers/database.dart';

void main() {
  // Since Android 16 the phone asks before Back is used whether the app wants
  // it. If not, Back leaves the app.
  late bool appWantsBack;

  Future<void> openApp(
    WidgetTester tester,
    AppDatabase db, {
    Size size = const Size(412, 915),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    appWantsBack = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
          appWantsBack = call.arguments as bool;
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
    await pumpApp(tester, db);
  }

  Future<void> goBack(WidgetTester tester) async {
    expect(appWantsBack, isTrue, reason: 'Back would leave the app');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  testWidgetsWithDatabase('Back closes the menu, then leaves the app', (
    tester,
    db,
  ) async {
    await openApp(tester, db);
    expect(appWantsBack, isFalse);

    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    expect(find.byType(AppMenu), findsOneWidget);
    await goBack(tester);
    expect(find.byType(AppMenu), findsNothing);
    expect(appWantsBack, isFalse);

    // The same for a menu that was pulled in from the side, and closed by a
    // tap beside it.
    await tester.dragFrom(const Offset(2, 300), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.byType(AppMenu), findsOneWidget);
    expect(appWantsBack, isTrue);
    await tester.tapAt(const Offset(400, 300));
    await tester.pumpAndSettle();
    expect(find.byType(AppMenu), findsNothing);
    expect(appWantsBack, isFalse);
  });

  for (final (device, size) in const [
    ('phones', Size(412, 915)),
    ('tablets', Size(800, 1280)),
  ]) {
    testWidgetsWithDatabase('Back leads from every part of the app to the '
        'list, on $device', (tester, db) async {
      await openApp(tester, db, size: size);
      expect(
        find.byType(SideMenu),
        device == 'tablets' ? findsOneWidget : findsNothing,
      );
      for (final part in [
        'Calendar',
        'Flashcards',
        'Settings',
        'Help and feedback',
      ]) {
        await openPart(tester, part);
        expect(find.byType(AppMenu), findsNothing);
        await goBack(tester);
        expect(
          GoRouter.of(tester.element(find.byType(Scaffold).first))
              .state
              .uri
              .path,
          Routes.notebooks,
          reason: 'after $part',
        );
        expect(appWantsBack, isFalse, reason: 'after $part');
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
