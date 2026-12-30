import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/phone_backup_repository.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/sticker_repository.dart';
import 'package:lockin_z/data/services/backup_place.dart';
import 'package:lockin_z/data/services/phone_folder.dart';
import 'package:lockin_z/domain/models/notebook_file.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/domain/models/phone_backup.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/restored_backup.dart';
import 'package:lockin_z/domain/models/search_engine.dart';
import 'package:lockin_z/domain/models/sticker.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/ui/notebooks/practice_notebook.dart';
import 'package:path/path.dart' as p;

import '../../helpers/backup_phone.dart';
import '../../helpers/fonts.dart';
import '../../helpers/handwriting.dart';
import '../../helpers/hostile_notebook.dart';
import '../../helpers/images.dart';
import '../../helpers/pdf.dart';

const _today = 'LockIn Z backup 2026-12-25.lockinz';

Matcher _throwsProblem(PhoneBackupProblem problem) => throwsA(
  isA<PhoneBackupException>().having((e) => e.problem, 'problem', problem),
);

void main() {
  late Directory temp;
  late BackupPhone phone;
  var installs = 0;

  /// Installs the app on the phone [documents] is on, with none of the data
  /// it had before.
  BackupPhone install([Directory? documents]) {
    final phone = BackupPhone(
      Directory(p.join(temp.path, 'app ${installs++}')),
      documents ?? Directory(p.join(temp.path, 'Documents')),
    );
    addTearDown(phone.db.close);
    return phone;
  }

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('phone_backup');
    phone = install();
  });

  tearDown(() => temp.delete(recursive: true));

  final biology = hostileId(1);

  Future<Sticker> addSticker(BackupPhone phone) =>
      StickerRepository(phone.db, phone.stickers).addSticker(
        width: 100,
        height: 50,
        ink: const [
          StickerInk(
            tool: StrokeTool.pen,
            color: 0xFF000000,
            width: 2,
            points: [StrokePoint(x: 1, y: 2, pressure: 0.5)],
          ),
        ],
        images: [
          (
            bytes: fakeImage(40, 30),
            name: 'Star.png',
            format: ImageFormat.png,
            x: 0,
            y: 0,
            width: 100,
            height: 50,
            crop: ImageCrop.whole,
            rotation: 0,
          ),
        ],
      );

  /// Opens the newest backup in [place], and brings back [ids], or all of it.
  Future<RestoredBackup> restore(
    BackupPhone phone,
    BackupPlace place, {
    Set<String>? ids,
    ExistingNotebooks existing = ExistingNotebooks.replace,
    bool withSettings = true,
    void Function(int done)? onProgress,
  }) async {
    final backup = await phone.backups.open(
      place,
      (await place.backups()).first,
    );
    return phone.backups.restore(
      backup,
      ids ?? {for (final each in backup.contents.notebooks) each.id},
      existing: existing,
      withSettings: withSettings,
      onProgress: onProgress,
    );
  }

  Archive openBackup(BackupPhone phone, [String name = _today]) =>
      ZipDecoder().decodeBytes(File(phone.pathOf(name)).readAsBytesSync());

  group('backing up', () {
    test('saves everything but the big files, and where those are', () async {
      await phone.addEverything();

      expect(await phone.backUp(), isTrue);

      expect(phone.backupNames, [_today]);
      expect(
        openBackup(phone).files.map((file) => file.name),
        unorderedEquals([
          'manifest.json',
          'settings.json',
          'copies.json',
          'notebooks/$biology.json',
        ]),
      );
      final status = await phone.backups.status();
      expect(status.isOn, isTrue);
      expect(status.last!.name, _today);
      expect(status.last!.savedAt, phone.now.toUtc());
      expect(status.size, File(phone.pathOf(_today)).lengthSync());
      expect(status.notCopied, 0);
      expect(status.problem, isNull);
    });

    test('brings everything back after the app was deleted', () async {
      await phone.addEverything();
      final font = appFont();
      await phone.fonts.write('file:Mine', font);
      final sticker = await addSticker(phone);
      await phone.settings.setSearchEngine(SearchEngine.bing);
      final chemistry = await phone.addNotebook('Chemistry');
      await phone.draw(chemistry.id);
      final before = await phone.contentOf(biology);
      await phone.backUp();

      final again = install();
      final restored = await restore(again, again.backups.here);

      expect(await again.titles(), unorderedEquals(['Biology', 'Chemistry']));
      expect(await again.contentOf(biology), before);
      expect(await again.linesIn(chemistry.id), 1);
      expect(
        await File(await again.pdfs.pathOf(hostileId(2))).readAsBytes(),
        minimalPdf(),
      );
      expect(
        await File(await again.images.pathOf(hostileId(3), ImageFormat.png))
            .readAsBytes(),
        fakeImage(40, 30),
      );
      expect(
        await File(await again.recordings.pathOf(hostileId(4))).readAsBytes(),
        [1, 2, 3, 4],
      );
      expect(restored.notebooks, hasLength(2));
      expect(restored.missing, 0);
      expect(restored.stickers, 1);
      expect(await again.stickers.fileIds(), hasLength(1));
      expect(sticker.id, isNotEmpty);
      expect(await again.fonts.keys(), ['file:Mine']);
      await again.settings.restoreUserSettings(restored.settings!);
      expect(await again.settings.searchEngine(), SearchEngine.bing);
    });

    test('moves to a new phone with a copy of the folder', () async {
      await phone.addEverything();
      await phone.backUp();
      final other = Directory(p.join(temp.path, 'New phone'));
      await _copyFolder(phone.documents, other);
      await phone.documents.delete(recursive: true);

      final again = install(other);
      final restored = await restore(again, again.backups.here);

      expect(restored.missing, 0);
      expect(await again.titles(), ['Biology']);
      expect(await again.pdfs.fileIds(), {hostileId(2)});
    });

    test('does nothing when nothing changed', () async {
      await phone.addEverything();
      await phone.backUp();
      final written = File(phone.pathOf(_today)).lastModifiedSync();
      final status = await phone.backups.status();
      phone.now = phone.now.add(const Duration(days: 1));

      expect(await phone.backUp(), isTrue);

      expect(phone.backupNames, [_today]);
      expect(File(phone.pathOf(_today)).lastModifiedSync(), written);
      expect(
        (await phone.backups.status()).last!.savedAt,
        status.last!.savedAt,
      );
    });

    test('replaces the file of the same day', () async {
      await phone.addEverything();
      await phone.backUp();
      await phone.draw(biology);
      phone.now = phone.now.add(const Duration(hours: 3));

      await phone.backUp();

      expect(phone.backupNames, [_today]);
      final again = install();
      await restore(again, again.backups.here);
      expect(await again.linesIn(biology), 2);
    });

    test('keeps a file of each day, and only the newest seven', () async {
      final notebook = await phone.addNotebook('Biology');
      for (var day = 0; day < 10; day++) {
        await phone.draw(notebook.id);
        await phone.backUp();
        phone.now = phone.now.add(const Duration(days: 1));
      }

      expect(phone.backupNames, [
        for (final day in [
          '2026-12-28', '2026-12-29', '2026-12-30', '2026-12-31', //
          '2027-01-01', '2027-01-02', '2027-01-03',
        ])
          'LockIn Z backup $day.lockinz',
      ]);
    });

    test('takes notebooks that stayed the same from the last file', () async {
      await phone.addEverything();
      final chemistry = await phone.addNotebook('Chemistry');
      for (var day = 0; day < 5; day++) {
        phone.now = phone.now.add(const Duration(days: 1));
        await phone.draw(chemistry.id);
        await phone.backUp();
      }
      final before = await phone.contentOf(biology);

      final again = install();
      await restore(again, again.backups.here);

      expect(await again.contentOf(biology), before);
      expect(await again.linesIn(chemistry.id), 5);
    });

    test('starts over when the last file is damaged or changed', () async {
      await phone.addEverything();
      final chemistry = await phone.addNotebook('Chemistry');
      Future<void> check(String why) async {
        await phone.draw(chemistry.id);
        await phone.backUp();
        final again = install();
        // The newest by name, as the clock here stands still.
        final backup = await again.backups.open(
          again.backups.here,
          (await again.backups.here.backups()).firstWhere(
            (each) => each.name == phone.backupNames.last,
          ),
        );
        await again.backups.restore(
          backup,
          {biology, chemistry.id},
          existing: ExistingNotebooks.replace,
          withSettings: false,
        );
        expect(await again.linesIn(biology), 1, reason: why);
      }

      await phone.backUp();
      final file = File(phone.pathOf(_today));
      final stamp = file.lastModifiedSync();
      // Damaged, but with the size and time it had.
      final bytes = file.readAsBytesSync();
      final at = bytes.length ~/ 3;
      file
        ..writeAsBytesSync(bytes..[at] ^= 0xFF)
        ..setLastModifiedSync(stamp);
      await check('damaged');
      expect(phone.backupNames, [_today]);

      File(phone.pathOf(_today)).deleteSync();
      await check('deleted');
      expect(phone.backupNames, [_today]);
    });

    test("leaves a file the user put in the last one's place", () async {
      await phone.addEverything();
      await phone.backUp();
      final other = File(phone.pathOf(_today))
        ..writeAsStringSync('from another phone')
        ..setLastModifiedSync(DateTime(2026, 12, 20));
      await phone.draw(biology);

      await phone.backUp();

      expect(other.readAsStringSync(), 'from another phone');
      expect(phone.backupNames, [
        'LockIn Z backup 2026-12-25 (2).lockinz',
        _today,
      ]);
    });

    test("never deletes backups that aren't its own", () async {
      final notebook = await phone.addNotebook('Biology');
      await phone.backUp();
      File(phone.pathOf('My own.lockinz')).writeAsStringSync('mine');
      File(phone.pathOf('LockIn Z backup 2020-01-01.lockinz'))
          .writeAsStringSync('from before');
      for (var day = 0; day < 9; day++) {
        phone.now = phone.now.add(const Duration(days: 1));
        await phone.draw(notebook.id);
        await phone.backUp();
      }

      expect(phone.backupNames, hasLength(PhoneBackupRepository.mostKept + 2));
      expect(phone.backupNames, contains('My own.lockinz'));
      expect(phone.backupNames, contains('LockIn Z backup 2020-01-01.lockinz'));
    });

    test('keeps the last one with notebooks when there are none', () async {
      final notebook = await phone.addNotebook('Biology');
      await phone.backUp();
      await phone.notebooks.deleteNotebook(notebook.id);

      // Nothing to save at all.
      expect(await phone.backUp(), isFalse);
      expect(phone.backupNames, [_today]);

      for (var day = 0; day < 10; day++) {
        await PlannerRepository(phone.db).add(
          PlanItem(
            id: '',
            title: 'Quiz $day',
            kind: PlanKind.exam,
            startsAt: DateTime(2026, 12, 26, 8),
            createdAt: phone.now,
            updatedAt: phone.now,
          ),
        );
        await phone.backUp();
        phone.now = phone.now.add(const Duration(days: 1));
      }

      expect(phone.backupNames, contains(_today));
      expect(phone.backupNames, hasLength(PhoneBackupRepository.mostKept));
      final again = install();
      final backup = await again.backups.open(
        again.backups.here,
        BackupFile(name: _today, savedAt: phone.now),
      );
      expect(backup.contents.notebooks.single.title, 'Biology');
    });

    test('leaves out the notebook to try things in, until something is '
        'written in it', () async {
      final practice = PracticeNotebook(phone.notebooks, phone.settings);
      final id = await practice.idToOpen();

      expect(await phone.backUp(), isFalse);
      expect(phone.backupNames, isEmpty);

      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      await (phone.db.update(
        phone.db.notebooks,
      )..where((row) => row.id.equals(id))).write(
        NotebooksCompanion(
          createdAt: Value(yesterday),
          updatedAt: Value(yesterday),
        ),
      );
      expect(await phone.backUp(), isFalse);
      await writeByHand(phone.db, id);
      expect(await phone.backUp(), isTrue);
      expect(phone.backupNames, [_today]);
    });

    test('has notebooks in Recently deleted, and says so', () async {
      await phone.addEverything();
      await phone.delete(biology);
      await phone.addNotebook('Chemistry');

      await phone.backUp();

      final backup = await phone.backups.open(
        phone.backups.here,
        (await phone.backups.here.backups()).first,
      );
      expect(
        [
          for (final each in backup.contents.notebooks)
            (each.title, each.isDeleted),
        ],
        [('Biology', true), ('Chemistry', false)],
      );
    });

    test('is turned off, but still works when asked', () async {
      await phone.addNotebook('Biology');
      await phone.backups.setOn(false);

      expect(await phone.backUp(), isFalse);
      expect(phone.backupNames, isEmpty);
      expect((await phone.backups.status()).isOn, isFalse);

      expect(await phone.backUp(always: true), isTrue);
      expect(phone.backupNames, [_today]);
      expect((await phone.backups.status()).isOn, isFalse);
    });

    test("says when the app may not keep files there", () async {
      await phone.addNotebook('Biology');
      phone.isAllowed = false;

      await expectLater(
        phone.backUp(),
        _throwsProblem(PhoneBackupProblem.notAllowed),
      );
      expect(
        (await phone.backups.status()).problem,
        PhoneBackupProblem.notAllowed,
      );

      phone.isAllowed = true;
      await phone.backUp();
      expect((await phone.backups.status()).problem, isNull);
    });

    test('makes room by deleting its own oldest backups', () async {
      final notebook = await phone.addNotebook('Biology');
      for (var day = 0; day < 4; day++) {
        await phone.backUp();
        phone.now = phone.now.add(const Duration(days: 1));
        await phone.draw(notebook.id);
      }
      expect(phone.backupNames, hasLength(4));
      phone.freeBytes = BackupFolder.spareBytes;

      await expectLater(
        phone.backUp(),
        _throwsProblem(PhoneBackupProblem.full),
      );

      // The last good one stays.
      expect(phone.backupNames, ['LockIn Z backup 2026-12-28.lockinz']);
      expect((await phone.backups.status()).problem, PhoneBackupProblem.full);
    });

    test('says how many files have no copy', () async {
      await phone.addEverything();
      // Too little for copies of files, but enough for a backup.
      phone.freeBytes = PhoneFolder.spareBytes;

      await phone.backUp();

      expect((await phone.backups.status()).notCopied, 3);
      phone.freeBytes = 1 << 40;
      await phone.backUp();
      expect((await phone.backups.status()).notCopied, 0);
    });

    test('goes on when one file cannot be copied', () async {
      await phone.addEverything();
      // A folder where the copy should go through.
      final inTheWay = File(p.join(phone.folder.path, 'Biology'));
      inTheWay
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('in the way');
      final errors = <FlutterErrorDetails>[];
      final report = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = report);

      await phone.backUp();

      expect(errors, isNotEmpty);
      expect(phone.backupNames, [_today]);
      expect((await phone.backups.status()).notCopied, 3);
    });

    test('says when it starts and ends', () async {
      await phone.addNotebook('Biology');
      final states = <bool>[];
      final listening = phone.backups.changes.listen(
        (_) => states.add(phone.backups.isBackingUp),
      );

      await phone.backUp();
      await pumpEventQueue();

      expect(states, [true, false]);
      await listening.cancel();
    });

    test('leaves nothing of its own behind in the app', () async {
      await phone.addEverything();
      await phone.backUp();
      await phone.draw(biology);
      await phone.backUp();

      expect([
        for (final entity in phone.inApp.listSync()) p.basename(entity.path),
      ], unorderedEquals(['pdfs', 'images', 'recordings']));
    });
  });

  group('a backup from before the app was installed', () {
    test('is offered once, while there is nothing in the app', () async {
      expect(await phone.backups.takeEarlier(), isNull);
      await phone.addNotebook('Biology');
      await phone.backUp();
      expect(await phone.backups.takeEarlier(), isNull, reason: 'its own');

      final again = install();
      final earlier = await again.backups.takeEarlier();
      expect(earlier!.canRead, isTrue);
      expect(await again.backups.takeEarlier(), isNull, reason: 'asked');

      final third = install();
      await third.addNotebook('Chemistry');
      expect(await third.backups.takeEarlier(), isNull, reason: 'in use');
    });

    test('is offered to those who only have the notebook to try things '
        'in', () async {
      await phone.addNotebook('Biology');
      await phone.backUp();

      final again = install();
      await PracticeNotebook(again.notebooks, again.settings).idToOpen();
      expect(await again.backups.takeEarlier(), isNotNull);
    });

    test('is found by its name where Android hides it', () async {
      await phone.addNotebook('Biology');
      await phone.backUp();

      final again = install()..now = DateTime(2027, 2, 3);
      final hidden = PhoneBackupRepository(
        again.db,
        files: again.files,
        copies: again.copies,
        folder: _HiddenFiles(again.phoneFolder),
        clock: () => again.now,
      );

      final earlier = await hidden.takeEarlier();
      expect(earlier!.canRead, isFalse);
      expect(earlier.savedAt, DateTime(2026, 12, 25));
    });

    test('is found the next time if there was none yet', () async {
      final again = install();
      expect(await again.backups.takeEarlier(), isNull);
      // The user copies the folder from their old phone.
      await phone.addNotebook('Biology');
      await phone.backUp();

      expect(await again.backups.takeEarlier(), isNotNull);
    });
  });

  group('bringing notebooks back', () {
    test('keeps those here and in the backup, if asked', () async {
      await phone.addEverything();
      await phone.backUp();
      await phone.draw(biology);

      final restored = await restore(
        phone,
        phone.backups.here,
        existing: ExistingNotebooks.keepBoth,
      );

      expect(await phone.titles(), ['Biology', 'Biology (2)']);
      expect(await phone.linesIn(biology), 2);
      final copy = restored.notebooks.single;
      expect(await phone.linesIn(copy.id), 1);
      // The copy has its own files.
      expect(restored.missing, 0);
      expect(await phone.pdfs.fileIds(), hasLength(2));
      expect(await phone.images.fileIds(), hasLength(2));
    });

    test('brings back only what was picked, and tells how far it is', () async {
      await phone.addEverything();
      final chemistry = await phone.addNotebook('Chemistry');
      final physics = await phone.addNotebook('Physics');
      await phone.backUp();
      final again = install();
      final progress = <int>[];

      final restored = await restore(
        again,
        again.backups.here,
        ids: {chemistry.id, physics.id},
        withSettings: false,
        onProgress: progress.add,
      );

      expect(await again.titles(), ['Chemistry', 'Physics']);
      expect(restored.settings, isNull);
      expect(progress, [1, 2]);
    });

    test('counts the files that are gone, and brings the rest', () async {
      await phone.addEverything();
      await phone.backUp();
      File(p.join(phone.folder.path, 'Biology', 'Lecture.pdf')).deleteSync();
      // No picture any more.
      File(p.join(phone.folder.path, 'Biology', 'Images', 'Cell.png'))
          .writeAsStringSync('damaged');

      final again = install();
      final restored = await restore(again, again.backups.here);

      expect(restored.missing, 2);
      expect(await again.linesIn(biology), 1);
      expect(await again.pdfs.fileIds(), isEmpty);
      expect(await again.images.fileIds(), isEmpty);
      expect(await again.recordings.finishedIds(), {hostileId(4)});
    });

    test('takes files made with "Back up everything" too', () async {
      await phone.addEverything();
      final path = await phone.files.exportEverything(
        settings: await phone.settings.userSettings(),
      );
      File(path)
        ..parent
        ..copySync(
          (Directory(p.join(phone.folder.path, 'Backup'))
                ..createSync(recursive: true))
              .uri
              .resolve('full.lockinz')
              .toFilePath(),
        );

      final again = install();
      final restored = await restore(again, again.backups.here);

      expect(restored.missing, 0);
      expect(await again.pdfs.fileIds(), {hostileId(2)});
      expect(await again.images.fileIds(), {hostileId(3)});
      expect(await again.recordings.finishedIds(), {hostileId(4)});
    });

    test('says when a file is no backup, or is gone', () async {
      Directory(p.join(phone.folder.path, 'Backup'))
          .createSync(recursive: true);
      File(phone.pathOf('notes.lockinz')).writeAsStringSync('nonsense');
      Future<OpenBackup> open(String name) => phone.backups.open(
        phone.backups.here,
        BackupFile(name: name, savedAt: phone.now),
      );

      for (final name in ['notes.lockinz', 'gone.lockinz']) {
        await expectLater(
          open(name),
          throwsA(isA<NotebookFileException>()),
          reason: name,
        );
      }
      await phone.backups.close();
      expect(
        Directory(p.join(phone.inApp.path, 'phone-backup')).existsSync(),
        isFalse,
      );
    });

    test('is backed up again as it is now', () async {
      await phone.addEverything();
      await phone.backUp();
      final again = install();
      await restore(again, again.backups.here);
      await again.settings.restoreUserSettings(const {});

      await again.backUp();

      // Beside the one it can't replace, and with the copies that are there.
      expect(again.backupNames, [
        'LockIn Z backup 2026-12-25 (2).lockinz',
        _today,
      ]);
      expect((await again.backups.status()).notCopied, 0);
      expect(
        Directory(p.join(again.folder.path, 'Biology'))
            .listSync()
            .map((entity) => p.basename(entity.path)),
        unorderedEquals(['Lecture.pdf', 'Images', 'Recordings']),
      );
    });
  });

  test('a file opened by itself says what is elsewhere', () async {
    await phone.addEverything();
    await phone.backUp();
    final again = install();

    final summary = await again.files.readSummary(phone.pathOf(_today));
    expect(summary.filesElsewhere, 3);

    // It can still be imported, without them.
    await again.files.importFile(
      phone.pathOf(_today),
      existing: ExistingNotebooks.replace,
    );
    expect(await again.linesIn(biology), 1);
    expect(
      (await phone.files.readSummary(phone.pathOf(_today))).filesElsewhere,
      0,
      reason: 'all here',
    );
  });
}

Future<void> _copyFolder(Directory from, Directory to) async {
  await for (final entity in from.list(recursive: true)) {
    if (entity is! File) continue;
    final copy = File(
      p.join(to.path, p.relative(entity.path, from: from.path)),
    );
    await copy.parent.create(recursive: true);
    await entity.copy(copy.path);
  }
}

/// The folder as Android shows it to an app installed again: its old files
/// are there, but not listed.
class _HiddenFiles extends BackupFolder {
  _HiddenFiles(super.folder);

  @override
  Future<List<BackupFile>> backups() async => const [];
}
