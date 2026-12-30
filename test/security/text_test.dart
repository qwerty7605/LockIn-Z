import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/app.dart';
import 'package:lockin_z/config/dependencies.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/database/notebook_data.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/phone_backup_repository.dart';
import 'package:lockin_z/data/repositories/phone_calendar_repository.dart';
import 'package:lockin_z/data/repositories/recording_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/repositories/storage_repository.dart';
import 'package:lockin_z/data/services/phone_calendar_service.dart';
import 'package:lockin_z/data/services/pretend_plans.dart';
import 'package:lockin_z/domain/models/app_look.dart';
import 'package:lockin_z/domain/models/notebook_file.dart';
import 'package:lockin_z/domain/models/opened_file.dart';
import 'package:lockin_z/domain/models/outside_text.dart';
import 'package:lockin_z/domain/models/phone_backup.dart';
import 'package:lockin_z/domain/models/phone_calendar.dart';
import 'package:lockin_z/domain/models/problem_report.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../helpers/ai.dart';
import '../helpers/app_files.dart';
import '../helpers/drive.dart';
import '../helpers/files.dart';
import '../helpers/fonts.dart';
import '../helpers/friends.dart';
import '../helpers/home_screen_widget.dart';
import '../helpers/hostile_notebook.dart';
import '../helpers/hostile_settings.dart';
import '../helpers/images.dart';
import '../helpers/opened_files.dart';
import '../helpers/pdf.dart';
import '../helpers/photos.dart';
import '../helpers/phone_backups.dart';
import '../helpers/phone_calendar.dart';
import '../helpers/phone_region.dart';
import '../helpers/phone_folder.dart';
import '../helpers/problems.dart';
import '../helpers/recording.dart';
import '../helpers/reminders.dart';
import '../helpers/study_sounds.dart';

/// Names and notes come from files, friends, the phone's calendar, websites
/// and the AI. Whatever they hold, every screen must still show: a list
/// that can't be drawn because of one name is an app that can't be used.
void main() {
  /// What people name or write, by what it's called in files.
  const texts = {
    'name',
    'title',
    'subtitle',
    'note',
    'freeDay',
    'code',
    'teacher',
    'room',
    'label',
    'bookmark',
    'content',
    'front',
    'back',
    'heading',
    'points',
    'question',
    'choices',
    'explanation',
  };

  /// [json] with every name and note as [text].
  Object? withText(Object? json, String text, [String key = '']) =>
      switch (json) {
        final Map<String, Object?> map => {
          for (final MapEntry(:key, :value) in map.entries)
            key: withText(value, text, key),
        },
        final List<Object?> list => [
          for (final value in list) withText(value, text, key),
        ],
        // A stroke's points are a text too: the numbers, in base64.
        final String points when key == 'points' && !points.contains(' ') =>
          points,
        String() when texts.contains(key) => text,
        _ => json,
      };

  for (final MapEntry(key: name, value: text) in hostileTexts.entries) {
    testWidgets('every screen shows with $name for names', (tester) async {
      tester.view
        ..physicalSize = const Size(360, 780)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = AppDatabase(NativeDatabase.memory());
      final now = DateTime.now();
      final settings = SettingsRepository(db);
      await settings.setAskedForPermissions();
      await settings.setAskedAboutDrive();
      await settings.setFriendsAccount({
        'id': 'me',
        'name': text,
        'tag': '4821',
        'token': 'made up',
      });
      await NotebookData.fromJson(
        jsonBytes(withText(goodNotebook(), text)),
        hostileId(1),
      ).insert(db, withAudio: {hostileId(4)});
      final other = await NotebookRepository(db).createNotebook(text);
      await settings.restoreUserSettings(
        withText(await goodSettings(notebookId: hostileId(1), now: now), text)!
            as Map<String, Object?>,
      );
      // Whoever made a sound file named it.
      final file = soundFile();
      final sound = await tester.runAsync(
        () => ownSounds(db).add(file.path, name: '$text.mp3'),
      );
      await settings.changeStudyTimer(
        (timer) => timer.withChoices(calm: sound),
      );
      final server = FakeFriendsServer()
        ..me = {'id': 'me', 'name': text, 'tag': '4821'}
        ..overview = {
          'friends': [
            {
              'id': 'leo',
              'name': text,
              'tag': '1234',
              'studyingUntil': now
                  .add(const Duration(minutes: 9))
                  .millisecondsSinceEpoch,
              'subject': text,
              'today': 3600,
              'week': 7200,
              'month': 7200,
              'total': 7200,
              'day': now.toIso8601String().substring(0, 10),
            },
          ],
          'incoming': [
            {'id': 'ana', 'name': text, 'tag': '5555'},
          ],
          'outgoing': [
            {'id': 'bo', 'name': text, 'tag': '5556'},
          ],
        };
      final calendar = FakePhoneCalendar(
        allowed: CalendarAccess.allowed,
        calendars: [
          PhoneCalendar(id: 'a', name: text, color: 0xFF1E5BD8, account: text),
        ],
        events: [
          PhoneEvent(
            id: 'e',
            calendarId: 'a',
            title: text,
            start: now,
            end: now.add(const Duration(hours: 1)),
          ),
        ],
      );
      final opened = FakeOpenedFiles();
      final log = MemoryErrorLog(
        jsonEncode([
          {
            'kind': text,
            'code': text,
            'part': text,
            'places': [text, text],
            'at': now.millisecondsSinceEpoch,
          },
        ]),
      );
      final problems = someProblems(db, log: log)
        // The keyboard and the clipboard only give whole letters.
        ..draft = (
          kind: FeedbackKind.problem,
          words: wellFormed(text),
          pictures: const [],
        );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ...appProviders(
              db,
              problems: problems,
              pdfStore: MemoryPdfStore(),
              recordingStore: MemoryRecordingStore(),
              imageStore: MemoryImageStore(),
              stickerStore: MemoryImageStore(),
              coverStore: MemoryImageStore(),
              schedulePhotoStore: MemoryImageStore(),
              fontStore: MemoryFontStore(),
              soundStore: MemorySoundStore(),
              scanStore: MemoryScanStore(),
              pictureDecoder: FakePictureDecoder(),
              googleAccount: FakeGoogleAccount(),
              reminders: FakeReminders(),
              studySoundPlayer: FakeStudySoundPlayer(),
              friendsApi: server.api(),
              openAi: FakeOpenAi(),
              showAiCosts: true,
              planServer: PretendPlanServer(),
              shop: PretendShop(),
              homeScreenWidget: FakeHomeScreenWidget(),
              openedFiles: opened,
              phoneRegion: const FakePhoneRegion(isPhilippines: true),
            ),
            Provider<PhoneCalendarRepository>(
              create: (_) => PhoneCalendarRepository(db, service: calendar),
            ),
            Provider<PdfRepository>(
              create: (_) =>
                  PdfRepository(db, MemoryPdfStore(), reader: _NoNewPdfs()),
            ),
            Provider<RecordingRepository>(
              create: (_) => FakeRecordingParts().repository(db),
            ),
            Provider<PhoneBackupRepository>(
              create: (_) => FakePhoneBackups()
                ..here = FakeBackupPlace({
                  BackupFile(
                    name: '$text.lockinz',
                    savedAt: now,
                  ): NotebookFileSummary([
                    NotebookFileEntry(
                      id: hostileId(9),
                      title: wellFormed(text),
                      updatedAt: now,
                    ),
                  ]),
                }),
            ),
            Provider<StorageRepository>(
              create: (_) => StorageRepository(
                db,
                files: FakeAppFiles(),
                phoneFolder: FakePhoneFolder(),
              ),
            ),
          ],
          child: const LockInZApp(look: AppLook()),
        ),
      );

      Future<void> settle() async {
        for (var i = 0; i < 7; i++) {
          await tester.pump(const Duration(milliseconds: 120));
        }
      }

      await settle();
      final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
      for (final route in [
        Routes.notebooks,
        Routes.notebook(hostileId(1)),
        Routes.notebook(hostileId(1), beside: other.id),
        Routes.studyPath(hostileId(1)),
        Routes.versionsPath(hostileId(1)),
        Routes.plannerPath,
        Routes.statsPath,
        Routes.flashcardsPath,
        Routes.schedulePath,
        Routes.friendsPath,
        Routes.storagePath,
        Routes.binPath,
        Routes.lookPath,
        Routes.focusPath,
        Routes.aiPath,
        Routes.plansPath,
        Routes.backupPath,
        Routes.phoneRestorePath,
        Routes.driveBackupPath,
        Routes.scanPath,
        Routes.settingsPath,
        Routes.helpPath,
        Routes.reportPath,
      ]) {
        final time = Stopwatch()..start();
        router.go(route);
        await settle();

        void check(String what) {
          expect(tester.takeException(), isNull, reason: what);
          expect(
            time.elapsed,
            lessThan(const Duration(seconds: 10)),
            reason: what,
          );
        }

        check(route);
        if (route == Routes.reportPath) {
          final sent = find.text("See what's sent");
          // Not by dragging, which would scroll the long words instead.
          final list = tester
              .state<ScrollableState>(find.byType(Scrollable).first)
              .position;
          while (sent.evaluate().isEmpty &&
              list.pixels < list.maxScrollExtent) {
            list.jumpTo(math.min(list.pixels + 200, list.maxScrollExtent));
            await tester.pump();
          }
          await tester.ensureVisible(sent);
          await tester.pump();
          await tester.tap(sent);
          await settle();
          check("$route, what's sent");
        }
        if (route == Routes.focusPath) {
          await tester.tap(find.byIcon(LucideIcons.volume2).first);
          await settle();
          check('$route, sounds');
          expect(find.text('Add your own'), findsOneWidget);
        }
        if (route != Routes.schedulePath) continue;
        // Its other half, with the names and notes on the picture itself.
        for (final part in ['Picture', 'Words']) {
          time.reset();
          final shown = find.text(part).first;
          await tester.ensureVisible(shown);
          await settle();
          await tester.tap(shown);
          await settle();
          check('$route, $part');
        }
      }

      // Files other apps send, whose names are shown too.
      router.go(Routes.notebooks);
      await settle();
      final junk = File(
        '${Directory.systemTemp.createTempSync('text_test').path}/junk',
      )..writeAsStringSync('PK and nothing else');
      addTearDown(() => junk.parent.deleteSync(recursive: true));
      for (final kind in FileKind.values) {
        opened.open(sentFile(junk.path, kind, name: text));
        await readFiles(tester);
        await settle();
        expect(tester.takeException(), isNull, reason: '$kind');
        if (kind == FileKind.picture) {
          await tester.tap(find.text('Add it to a notebook'));
          await settle();
          expect(tester.takeException(), isNull, reason: 'notebooks');
          expect(find.text('Add it to'), findsOneWidget);
          await tester.binding.handlePopRoute();
          await settle();
        }
      }

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
      await db.close();
    });
  }
}

/// Reads the PDFs that are here, but none another app sends, which the user
/// is told about by its name.
class _NoNewPdfs extends FakePdfReader {
  @override
  Future<List<Size>> pageSizes(String path) async =>
      throw const FormatException('Not a PDF');
}
