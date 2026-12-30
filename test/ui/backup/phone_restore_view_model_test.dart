import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/image_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/recording_repository.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/domain/models/guide_part.dart';
import 'package:lockin_z/domain/models/notebook_file.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/search_engine.dart';
import 'package:lockin_z/ui/backup/view_models/phone_restore_view_model.dart';
import 'package:path/path.dart' as p;

import '../../helpers/alarms.dart';
import '../../helpers/backup_phone.dart';
import '../../helpers/hostile_notebook.dart';
import '../../helpers/images.dart';
import '../../helpers/pdf.dart';
import '../../helpers/recording.dart';
import '../../helpers/reminders.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Directory temp;
  var installs = 0;
  late FakeAlarms alarms;

  /// Installs the app, with none of the data it had before.
  BackupPhone install() {
    final phone = BackupPhone(
      Directory(p.join(temp.path, 'app ${installs++}')),
      Directory(p.join(temp.path, 'Documents')),
    );
    addTearDown(phone.db.close);
    return phone;
  }

  /// Opens the screen, once it shows what there is. It closes at the end,
  /// unless the test [closes] it.
  Future<PhoneRestoreViewModel> open(
    BackupPhone phone, {
    bool closes = false,
  }) async {
    final viewModel = PhoneRestoreViewModel(
      phoneBackupRepository: phone.backups,
      settingsRepository: phone.settings,
      plannerRepository: PlannerRepository(phone.db),
      reminderRepository: ReminderRepository(FakeReminders(), alarms: alarms),
      pdfRepository: PdfRepository(
        phone.db,
        phone.pdfs,
        reader: FakePdfReader(),
      ),
      recordingRepository: RecordingRepository(
        phone.db,
        phone.recordings,
        recorder: FakeVoiceRecorder(MemoryRecordingStore()),
        player: FakeVoicePlayer(),
      ),
      imageRepository: ImageRepository(
        phone.db,
        phone.images,
        decoder: FakePictureDecoder(),
      ),
    );
    if (!closes) addTearDown(viewModel.dispose);
    await _loaded(viewModel);
    return viewModel;
  }

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('phone_restore');
    alarms = FakeAlarms();
  });

  tearDown(() => temp.delete(recursive: true));

  final biology = hostileId(1);

  test('brings back all there was before the app was deleted', () async {
    final before = install();
    await before.addEverything();
    await before.settings.setSearchEngine(SearchEngine.bing);
    final deleted = await before.addNotebook('Old drafts');
    await before.delete(deleted.id);
    final now = DateTime.now().toUtc();
    await PlannerRepository(before.db).add(
      PlanItem(
        id: '',
        title: 'Biology',
        kind: PlanKind.lesson,
        startsAt: now.add(const Duration(days: 1)),
        remindBefore: const Duration(minutes: 30),
        alarm: true,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await before.backUp();

    final after = install();
    await after.settings.startGuide();
    final viewModel = await open(after);
    expect(viewModel.problem, isNull);
    expect(viewModel.backups, hasLength(1));
    expect(viewModel.isSelected(biology), isTrue);
    expect(viewModel.isSelected(deleted.id), isFalse);
    expect(viewModel.withSettings, isTrue);
    final restored = await viewModel.restore(
      existing: ExistingNotebooks.replace,
    );
    await pumpEventQueue();

    expect(restored.missing, 0);
    expect(await after.contentOf(biology), await before.contentOf(biology));
    expect(await after.titles(), ['Biology']);
    // The files came from the folder, and stayed after the cleanup.
    expect(await after.pdfs.fileIds(), {hostileId(2)});
    expect(await after.images.fileIds(), {hostileId(3)});
    expect(await after.recordings.finishedIds(), {hostileId(4)});
    expect(await after.settings.searchEngine(), SearchEngine.bing);
    // Alarms ring without opening the planner first.
    expect(alarms.ringing.single.title, 'Class: Biology');
    // Whoever has a backup needs nobody to show them around.
    expect(await after.settings.takeGuidePart(GuidePart.home), isFalse);
  });

  test('goes back to another day', () async {
    final phone = install();
    final notebook = await phone.addNotebook('Biology');
    await phone.draw(notebook.id);
    await phone.backUp();
    phone.now = phone.now.add(const Duration(days: 1));
    await phone.draw(notebook.id);
    await phone.backUp();

    final viewModel = await open(phone);
    // Nothing to bring back: it's all here.
    expect(viewModel.selectedCount, 0);
    expect(viewModel.withSettings, isFalse);
    expect(viewModel.backups, hasLength(2));

    await viewModel.show(viewModel.backups.last);
    viewModel.toggle(notebook.id);
    expect(viewModel.selectedHere.single.title, 'Biology');
    await viewModel.restore(existing: ExistingNotebooks.replace);

    expect(await phone.linesIn(notebook.id), 1);
  });

  test("leaves nothing of the backup's copy behind", () async {
    final phone = install();
    await phone.addNotebook('Biology');
    await phone.backUp();
    final viewModel = await open(phone, closes: true);
    final copies = Directory(p.join(phone.inApp.path, 'phone-backup'));
    expect(copies.listSync(), hasLength(1));

    viewModel.dispose();
    await phone.backups.close();

    expect(copies.existsSync(), isFalse);
  });

  test('says when the device has no way to pick a folder', () async {
    final viewModel = await open(install());

    expect(
      viewModel.problemFor(
        PlatformException(code: 'not_picked'),
        StackTrace.empty,
      ),
      PhoneRestoreProblem.cannotPick,
    );
  });
}

Future<void> _loaded(PhoneRestoreViewModel viewModel) async {
  while (viewModel.isLoading) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}
