import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/repositories/version_repository.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/versions/view_models/version_history_view_model.dart';
import 'package:lockin_z/ui/versions/widgets/version_history_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/database.dart';
import '../../helpers/images.dart';
import '../../helpers/pdf.dart';
import '../../helpers/recording.dart';

/// Brings versions back only once [ready] is done, like a long notebook's.
class _SlowVersions extends VersionRepository {
  _SlowVersions(AppDatabase db)
    : super(
        db,
        MemoryPdfStore(),
        MemoryImageStore(),
        MemoryRecordingStore(),
        inBackground: false,
      );

  final ready = Completer<void>();

  @override
  Future<void> restore(String versionId) async {
    await ready.future;
    await super.restore(versionId);
  }
}

Future<void> _pump(
  WidgetTester tester,
  AppDatabase db,
  String id, {
  VersionRepository? repository,
  String? beside,
}) async {
  final versions =
      repository ??
      VersionRepository(
        db,
        MemoryPdfStore(),
        MemoryImageStore(),
        MemoryRecordingStore(),
        inBackground: false,
      );
  final router = GoRouter(
    initialLocation: beside == null
        ? Routes.versionsPath(id)
        : Routes.notebook(id, beside: beside),
    routes: [
      GoRoute(
        path: Routes.notebooks,
        builder: (_, _) => const Text('Notebooks'),
        routes: [
          GoRoute(
            path: Routes.editor,
            builder: (_, state) =>
                Text('Editor for ${state.pathParameters['id']}'),
            routes: [
              GoRoute(
                path: Routes.versions,
                builder: (_, state) => ChangeNotifierProvider(
                  create: (_) => VersionHistoryViewModel(
                    versionRepository: versions,
                    settingsRepository: SettingsRepository(db),
                    notebookId: state.pathParameters['id']!,
                  ),
                  child: const VersionHistoryScreen(),
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.pumpAndSettle();
  if (beside != null) {
    unawaited(router.push(Routes.versionsPath(id)));
    await tester.pumpAndSettle();
  }
}

Future<void> _draw(AppDatabase db, String pageId, int n) =>
    PageRepository(db).applyChange(
      PageChange(
        addedStrokes: [
          Stroke(
            id: '01936f1e-0000-7000-8000-${'$n'.padLeft(12, '0')}',
            pageId: pageId,
            tool: StrokeTool.pen,
            color: 0xFF000000,
            width: 2,
            points: const [StrokePoint(x: 1, y: 2, pressure: 0.5)],
            startedAt: DateTime.now().toUtc(),
          ),
        ],
      ),
    );

void main() {
  testWidgetsWithDatabase('saves a version, then brings it back', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final pageId = (await PageRepository(db).getPages(notebook.id)).single.id;
    await _draw(db, pageId, 1);
    await _pump(tester, db, notebook.id);
    expect(find.textContaining('No versions yet'), findsOneWidget);

    await tester.tap(find.byTooltip('Save a version now'));
    await tester.pumpAndSettle();
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Biology · 1 page'), findsOneWidget);

    await tester.tap(find.byTooltip('Save a version now'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing changed since the last version.'), findsOne);

    await _draw(db, pageId, 2);
    await tester.tap(find.text('Biology · 1 page'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore this version'));
    // Let the test's clock run until the notebook opens again.
    final editor = find.text('Editor for ${notebook.id}');
    for (var frame = 0; frame < 200 && editor.evaluate().isEmpty; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    // Drift tidies up after the closed screen on the test's clock; the
    // checks below wait for it.
    await tester.pump(const Duration(seconds: 5));

    expect(find.text('Editor for ${notebook.id}'), findsOneWidget);
    expect(await db.select(db.strokes).get(), hasLength(1));
    // How it was before is a version too.
    expect(await db.select(db.notebookVersions).get(), hasLength(2));
  });

  testWidgetsWithDatabase('opens the notebook beside it again as well', (
    tester,
    db,
  ) async {
    final biology = await NotebookRepository(db).createNotebook('Biology');
    final chemistry = await NotebookRepository(db).createNotebook('Chemistry');
    // Of the one on the right.
    for (final id in [chemistry.id, biology.id]) {
      await _pump(tester, db, biology.id, beside: chemistry.id);
      final router = GoRouter.of(tester.element(find.byType(Scaffold)));
      if (id == chemistry.id) {
        router.pop();
        await tester.pumpAndSettle();
        unawaited(router.push(Routes.versionsPath(id)));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byTooltip('Save a version now'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining(' · 1 page'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Restore this version'));
      final editor = find.text('Editor for ${biology.id}');
      for (var frame = 0; frame < 200 && editor.evaluate().isEmpty; frame++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
      expect(
        '${router.state.uri}',
        Routes.notebook(biology.id, beside: chemistry.id),
      );
      await tester.pump(const Duration(seconds: 5));
    }
  });

  testWidgetsWithDatabase('stays until the version is back', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final versions = _SlowVersions(db);
    await _pump(tester, db, notebook.id, repository: versions);
    await tester.tap(find.byTooltip('Save a version now'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Biology · 1 page'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore this version'));
    await tester.pump(const Duration(seconds: 1));

    // Ink drawn in the notebook now would be lost.
    await tester.tap(find.byTooltip('Back'));
    await tester.pump(const Duration(seconds: 1));
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Version history'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    versions.ready.complete();
    await tester.pumpAndSettle();
    expect(find.text('Editor for ${notebook.id}'), findsOneWidget);
  });

  testWidgetsWithDatabase('asks before a version is deleted', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await _pump(tester, db, notebook.id);
    await tester.tap(find.byTooltip('Save a version now'));
    await tester.pumpAndSettle();
    for (final (answer, isLeft) in [('Cancel', true), ('Delete', false)]) {
      await tester.tap(find.text('Biology · 1 page'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete this version'));
      await tester.pumpAndSettle();
      expect(find.text('Delete this version?'), findsOneWidget);
      await tester.tap(find.text(answer));
      await tester.pumpAndSettle();
      expect(
        find.text('Biology · 1 page'),
        isLeft ? findsOneWidget : findsNothing,
      );
    }
  });

  testWidgetsWithDatabase('opens a version as a copy', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await _pump(tester, db, notebook.id);
    await tester.tap(find.byTooltip('Save a version now'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Biology · 1 page'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open as a copy'));
    await tester.pumpAndSettle();

    final notebooks = await db.select(db.notebooks).get();
    expect(notebooks, hasLength(2));
    final copy = notebooks.firstWhere((row) => row.id != notebook.id);
    expect(copy.title, startsWith('Biology (Today, '));
    expect(find.text('Editor for ${copy.id}'), findsOneWidget);
  });
}
