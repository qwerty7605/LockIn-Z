import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/backup_place.dart';
import 'package:lockin_z/data/services/phone_folder.dart';
import 'package:lockin_z/domain/models/phone_backup.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late Directory root;
  late int freeBytes;
  late bool allowed;
  late BackupFolder folder;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('backup_place');
    root = Directory(p.join(temp.path, 'LockIn Z'));
    freeBytes = 1 << 40;
    allowed = true;
    folder = BackupFolder(
      PhoneFolder(
        documents: () async => allowed ? temp.path : null,
        freeBytes: () async => freeBytes,
      ),
    );
  });

  tearDown(() => temp.delete(recursive: true));

  File file(String path) => File(p.join(root.path, path));

  void write(String path, String text, {DateTime? at}) {
    file(path).parent.createSync(recursive: true);
    file(path).writeAsStringSync(text);
    if (at != null) file(path).setLastModifiedSync(at);
  }

  List<String> names() => [
    for (final entity in Directory(p.join(root.path, 'Backup')).listSync())
      p.basename(entity.path),
  ]..sort();

  /// Keeps a backup saying [text].
  Future<BackupFile> keep(
    String text, {
    DateTime? savedAt,
    String? replacing,
  }) async {
    root.createSync();
    final path = (await folder.newPath(size: 10))!;
    File(path).writeAsStringSync(text);
    return folder.keep(
      path,
      savedAt: savedAt ?? DateTime(2026, 12, 25, 9),
      replacing: replacing,
    );
  }

  test('names backups after their day', () {
    final day = DateTime(2027, 1, 5);

    expect(BackupPlace.nameFor(day), 'LockIn Z backup 2027-01-05.lockinz');
    expect(
      BackupPlace.nameFor(day, number: 2),
      'LockIn Z backup 2027-01-05 (2).lockinz',
    );
  });

  test('knows paths that could lead out of the folder', () {
    expect(BackupPlace.partsOf('Biology/Week 1.pdf'), [
      'Biology',
      'Week 1.pdf',
    ]);
    expect(BackupPlace.partsOf('a..b/c.pdf'), ['a..b', 'c.pdf']);
    for (final path in [
      '',
      '/',
      '/etc/passwd',
      '..',
      '../app/notes.sqlite',
      'Biology/../../notes.sqlite',
      'Biology/./Week 1.pdf',
      'Biology//Week 1.pdf',
      'Biology/',
      r'Biology\..\..\notes.sqlite',
      'Biology/Week 1.pdf\x00.png',
      'a' * 1001,
    ]) {
      expect(BackupPlace.partsOf(path), isNull, reason: path);
    }
  });

  group('the folder on this device', () {
    test('keeps a backup under the name of its day', () async {
      final kept = await keep('one');

      expect(kept.name, 'LockIn Z backup 2026-12-25.lockinz');
      expect(kept.savedAt, DateTime(2026, 12, 25, 9));
      expect(kept.size, 3);
      expect(names(), [kept.name]);
      expect(file('Backup/${kept.name}').readAsStringSync(), 'one');
    });

    test("doesn't touch a backup with the same name", () async {
      final first = await keep('one');

      final second = await keep('two');

      expect(second.name, 'LockIn Z backup 2026-12-25 (2).lockinz');
      expect(file('Backup/${first.name}').readAsStringSync(), 'one');
    });

    test('replaces the one asked to', () async {
      final first = await keep('one');

      final second = await keep('two', replacing: first.name);

      expect(second.name, first.name);
      expect(names(), [first.name]);
      expect(file('Backup/${first.name}').readAsStringSync(), 'two');
    });

    test('leaves room on the device', () async {
      root.createSync();
      freeBytes = BackupFolder.spareBytes + 99;

      expect(await folder.newPath(size: 99), isNotNull);
      await expectLater(
        folder.newPath(size: 100),
        throwsA(isA<PhoneFullException>()),
      );
    });

    test('has no place for backups where the app may not keep files', () async {
      expect(await folder.newPath(size: 1), isNull, reason: 'no folder yet');
      root.createSync();
      allowed = false;

      expect(await folder.newPath(size: 1), isNull);
      expect(await folder.backups(), isEmpty);
      expect(await folder.newestDay(DateTime(2026, 12, 25)), isNull);
      expect(await folder.copyFile('a', p.join(temp.path, 'b')), isFalse);
    });

    test('clears away a backup that was cut off', () async {
      write('Backup/.saving-123', 'half');
      write('Backup/notes.txt', "the user's");

      await folder.newPath(size: 1);

      expect(names(), ['notes.txt']);
    });

    test('tells a backup from another put in its place', () async {
      final kept = await keep('one');
      final stamp = await folder.stampOf(kept.name);
      expect(stamp, isNotNull);
      expect(await folder.stampOf(kept.name), stamp);

      write('Backup/${kept.name}', 'two', at: DateTime(2026, 12, 20));

      expect(await folder.stampOf(kept.name), isNot(stamp));
      await folder.delete(kept.name);
      expect(await folder.stampOf(kept.name), isNull);
    });

    test('lists the backups, newest first', () async {
      write('Backup/old.lockinz', 'one', at: DateTime(2026, 12, 1));
      write('Backup/new.LOCKINZ', 'four', at: DateTime(2026, 12, 2));
      write('Backup/.saving-1', 'half', at: DateTime(2026, 12, 3));
      write('Backup/notes.txt', 'no backup');
      write('Backup/folder.lockinz/a.txt', 'a folder');

      final backups = await folder.backups();

      expect(
        [for (final each in backups) (each.name, each.savedAt.day, each.size)],
        [('new.LOCKINZ', 2, 4), ('old.lockinz', 1, 3)],
      );
    });

    test('lists only the newest of very many', () async {
      for (var i = 0; i < 150; i++) {
        write(
          'Backup/$i.lockinz',
          '',
          at: DateTime(2026).add(Duration(days: i)),
        );
      }

      final backups = await folder.backups();

      expect(backups, hasLength(BackupPlace.mostBackups));
      expect(backups.first.name, '149.lockinz');
      expect(backups.last.name, '50.lockinz');
    });

    test('finds the day of a backup it may not list', () async {
      final today = DateTime(2026, 12, 25, 23, 59);
      expect(await folder.newestDay(today), isNull);

      write('Backup/LockIn Z backup 2025-03-01.lockinz', '');
      write('Backup/LockIn Z backup 2026-03-08.lockinz', '');
      // From a phone whose clock is ahead.
      write('Backup/LockIn Z backup 2027-03-08.lockinz', '');

      expect(await folder.newestDay(today), DateTime(2026, 3, 8));
    });

    test('copies files out of the folder, and only out of it', () async {
      write('Biology/Week 1.pdf', 'a PDF');
      write('Backup/a.lockinz', 'a backup');
      final secret = File(p.join(temp.path, 'secret'))
        ..writeAsStringSync('secret');
      Link(p.join(root.path, 'link.pdf')).createSync(secret.path);
      Link(p.join(root.path, 'up')).createSync(temp.path);
      final target = File(p.join(temp.path, 'copy'));

      expect(await folder.copyFile('Biology/Week 1.pdf', target.path), isTrue);
      expect(target.readAsStringSync(), 'a PDF');
      expect(await folder.copyBackup('a.lockinz', target.path), isTrue);
      expect(target.readAsStringSync(), 'a backup');
      target.deleteSync();

      for (final path in [
        'Biology/Week 2.pdf',
        'Biology',
        '../secret',
        'Biology/../../secret',
        secret.path,
        'link.pdf',
        'up/secret',
      ]) {
        expect(await folder.copyFile(path, target.path), isFalse, reason: path);
        expect(target.existsSync(), isFalse, reason: path);
      }
      expect(await folder.copyBackup('../../secret', target.path), isFalse);
      expect(target.existsSync(), isFalse);
    });
  });

  group('a folder the user picked', () {
    const channel = MethodChannel('lockin_z/picked_folder');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    late List<MethodCall> calls;
    late PickedFolder picked;
    setUp(() => picked = PickedFolder('content://tree'));

    void answer(Object? Function(MethodCall call) answer) {
      calls = [];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return answer(call);
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }

    test('lists its backups, newest first', () async {
      answer(
        (_) => [
          {'name': 'a.lockinz', 'modified': 1000, 'size': 5},
          {'name': 'b.lockinz', 'modified': 3000, 'size': 6},
          {'name': 'notes.txt', 'modified': 4000, 'size': 7},
          {'name': 'c.lockinz', 'modified': 'never', 'size': 7},
          'nonsense',
        ],
      );

      final backups = await picked.backups();

      expect(
        [for (final each in backups) each.name],
        ['b.lockinz', 'a.lockinz'],
      );
      expect(backups.last.savedAt, DateTime.fromMillisecondsSinceEpoch(1000));
      expect(calls.single.arguments, {
        'folder': 'content://tree',
        'path': 'Backup',
      });
      expect(picked.hasCopies, isTrue);
    });

    test(
      'finds them when Documents was picked, or only their folder',
      () async {
        Object? files(MethodCall call, String backupsIn) =>
            (call.arguments as Map)['path'] == backupsIn
            ? [
                {'name': 'a.lockinz', 'modified': 1000, 'size': 5},
              ]
            : const <Object?>[];
        String asked() => (calls.last.arguments as Map)['path'] as String;

        answer(
          (call) =>
              call.method == 'copy' ? true : files(call, 'LockIn Z/Backup'),
        );
        expect(await picked.backups(), hasLength(1));
        expect(picked.hasCopies, isTrue);
        await picked.copyBackup('a.lockinz', '/app/b');
        expect(asked(), 'LockIn Z/Backup/a.lockinz');
        await picked.copyFile('Biology/Week 1.pdf', '/app/a.pdf');
        expect(asked(), 'LockIn Z/Biology/Week 1.pdf');
        final before = calls.length;
        expect(await picked.copyFile('../secret', '/app/a.pdf'), isFalse);
        expect(calls, hasLength(before));

        answer((call) => call.method == 'copy' ? true : files(call, ''));
        expect(await picked.backups(), hasLength(1));
        expect(picked.hasCopies, isFalse);
        await picked.copyBackup('a.lockinz', '/app/b');
        expect(asked(), 'a.lockinz');
        expect(await picked.copyFile('Biology/Week 1.pdf', '/app/a'), isFalse);
        expect(asked(), 'a.lockinz');

        answer((_) => const <Object?>[]);
        expect(await picked.backups(), isEmpty);
      },
    );

    test('copies files, but asks for none outside it', () async {
      answer((_) => true);

      expect(await picked.copyFile('Biology/Week 1.pdf', '/app/a.pdf'), isTrue);
      expect(await picked.copyBackup('a.lockinz', '/app/b'), isTrue);
      expect(await picked.copyFile('../notes.sqlite', '/app/a.pdf'), isFalse);

      expect(
        [for (final call in calls) (call.arguments as Map)['path']],
        ['Biology/Week 1.pdf', 'Backup/a.lockinz'],
      );
    });

    test('says when a file is gone, and when the device is full', () async {
      answer((_) => false);
      expect(await picked.copyFile('a.pdf', '/app/a.pdf'), isFalse);

      answer((_) => throw PlatformException(code: 'not_read'));
      expect(await picked.copyFile('a.pdf', '/app/a.pdf'), isFalse);

      answer((_) => throw PlatformException(code: 'full'));
      await expectLater(
        picked.copyFile('a.pdf', '/app/a.pdf'),
        throwsA(isA<PhoneFullException>()),
      );
    });
  });
}
