import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/phone_folder_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/permissions/view_models/permissions_view_model.dart';
import 'package:lockin_z/ui/permissions/widgets/permissions_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/database.dart';
import '../../helpers/images.dart';
import '../../helpers/pdf.dart';
import '../../helpers/recording.dart';

/// Opens the screen over a stand-in for the notebook list.
Future<FakeRecordingParts> _pumpScreen(
  WidgetTester tester,
  AppDatabase db, {
  Size size = const Size(412, 915),
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final parts = FakeRecordingParts();
  final router = GoRouter(
    routes: [
      GoRoute(
        path: Routes.notebooks,
        builder: (context, state) => const Text('Notebook list'),
        routes: [
          GoRoute(
            path: Routes.permissions,
            builder: (context, state) => ChangeNotifierProvider(
              create: (_) => PermissionsViewModel(
                recordingRepository: parts.repository(db),
                phoneFolderRepository: PhoneFolderRepository(
                  db,
                  MemoryPdfStore(),
                  parts.store,
                  MemoryImageStore(),
                  permissions: parts.permissions,
                ),
                settingsRepository: SettingsRepository(db),
              ),
              child: const PermissionsScreen(),
            ),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  router.push(Routes.permissionsPath).ignore();
  await tester.pumpAndSettle();
  return parts;
}

void main() {
  testWidgetsWithDatabase('says what it uses, then has the phone ask', (
    tester,
    db,
  ) async {
    final parts = await _pumpScreen(tester, db);
    expect(find.text('What it uses on your phone'), findsOneWidget);
    expect(find.text('Microphone'), findsOneWidget);
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Storage'), findsOneWidget);
    expect(parts.recorder.timesAsked, 0);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(parts.recorder.timesAsked, 1);
    expect(parts.permissions.calls, ['notifications', 'files']);
    expect(await SettingsRepository(db).askedForPermissions(), isTrue);
    expect(find.text('Notebook list'), findsOneWidget);
  });

  testWidgetsWithDatabase('asks for the rest when asking for one fails', (
    tester,
    db,
  ) async {
    final parts = await _pumpScreen(tester, db);
    parts.recorder.askError = StateError('No microphone');

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isStateError);
    expect(parts.permissions.calls, ['notifications', 'files']);
    expect(find.text('Notebook list'), findsOneWidget);
  });

  testWidgetsWithDatabase('calls a tablet a tablet, however it is held', (
    tester,
    db,
  ) async {
    await _pumpScreen(tester, db, size: const Size(1280, 800));
    expect(find.text('What it uses on your tablet'), findsOneWidget);
  });
}
