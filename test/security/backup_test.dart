// Trying this much takes a while, and longer beside other tests.
@Timeout(Duration(minutes: 5))
library;

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/backup_place.dart';
import 'package:lockin_z/domain/models/notebook_file.dart';
import 'package:lockin_z/domain/models/restored_backup.dart';
import 'package:path/path.dart' as p;

import '../helpers/backup_phone.dart';
import '../helpers/hostile_notebook.dart';

/// The app keeps backups in a folder that other apps and people can get at,
/// and offers to bring back whatever is there.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Directory temp;
  late BackupPhone phone;
  final biology = hostileId(1);

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('hostile_backup');
    phone = BackupPhone(
      Directory(p.join(temp.path, 'app')),
      Directory(p.join(temp.path, 'Documents')),
    );
    await phone.addEverything();
    await phone.backUp();
  });

  tearDown(() async {
    await phone.db.close();
    await temp.delete(recursive: true);
  });

  /// What's in the backup there is, by name.
  Map<String, List<int>> contents() => {
    for (final file in ZipDecoder().decodeBytes(
      File(phone.pathOf(phone.backupNames.single)).readAsBytesSync(),
    ))
      file.name: file.content,
  };

  /// Plants a backup with [files] in it, newer than the app's own.
  void plant(Map<String, List<int>> files, [String name = 'Planted.lockinz']) {
    final archive = Archive();
    for (final MapEntry(key: name, value: bytes) in files.entries) {
      archive.addFile(ArchiveFile.bytes(name, bytes));
    }
    File(phone.pathOf(name))
      ..writeAsBytesSync(ZipEncoder().encodeBytes(archive))
      ..setLastModifiedSync(DateTime.now().add(const Duration(days: 1)));
  }

  /// Brings back all of the backup called [name] onto a new phone, and
  /// returns it. Null if the backup is refused.
  Future<(BackupPhone, RestoredBackup)?> bringBack([
    String name = 'Planted.lockinz',
  ]) async {
    final other = BackupPhone(
      Directory(p.join(temp.path, 'new app')),
      phone.documents,
    );
    addTearDown(other.db.close);
    final place = other.backups.here;
    final file = (await place.backups()).firstWhere(
      (file) => file.name == name,
    );
    try {
      final backup = await other.backups.open(place, file);
      return (
        other,
        await other.backups.restore(
          backup,
          {for (final each in backup.contents.notebooks) each.id},
          existing: ExistingNotebooks.keepBoth,
          withSettings: true,
        ),
      );
    } on NotebookFileException {
      return null;
    }
  }

  test('only takes files that are in the folder', () async {
    final secret = File(p.join(temp.path, 'secret.pdf'))
      ..writeAsBytesSync(utf8.encode('%PDF-1.4 not for anyone'));
    Directory(p.join(temp.path, 'more')).createSync();
    Link(p.join(phone.folder.path, 'Outside')).createSync(temp.path);
    Link(p.join(phone.folder.path, 'Shortcut.pdf')).createSync(secret.path);
    final files = contents();
    for (final path in [
      '../../secret.pdf',
      '../../../${p.basename(temp.path)}/secret.pdf',
      'Biology/../../../secret.pdf',
      secret.path,
      '/${secret.path}',
      'file://${secret.path}',
      'Outside/secret.pdf',
      'Shortcut.pdf',
      r'..\..\secret.pdf',
      'Shortcut.pdf\u0000',
      'Outside',
      '.',
      '..',
      '/',
      '',
      '~/secret.pdf',
      'x/' * 400000,
    ]) {
      plant({
        ...files,
        'copies.json': utf8.encode(
          jsonEncode({for (var id = 2; id <= 4; id++) hostileId(id): path}),
        ),
      });
      final (other, restored) = (await bringBack())!;

      expect(restored.notebooks, hasLength(1), reason: path);
      expect(restored.missing, 3, reason: path);
      expect(await other.pdfs.fileIds(), isEmpty, reason: path);
      expect(await other.images.fileIds(), isEmpty, reason: path);
      expect(await other.recordings.finishedIds(), isEmpty, reason: path);
      await other.db.close();
      other.inApp.deleteSync(recursive: true);
    }
  });

  test('refuses or opens a backup with any value anywhere', () async {
    final files = contents();
    var opened = 0;
    for (final name in ['manifest.json', 'copies.json']) {
      final good = jsonDecode(utf8.decode(files[name]!));
      final places = [const <Object>[], ...placesIn(good)];
      for (final place in places) {
        for (final value in hostileValues.values) {
          final Object? json;
          if (place.isEmpty) {
            json = value;
          } else {
            json = jsonDecode(jsonEncode(good));
            spoil(json! as Map<String, Object?>, place, value);
          }
          plant({...files, name: jsonBytes(json)});
          final file = (await phone.backups.here.backups()).first;
          expect(file.name, 'Planted.lockinz');
          try {
            await phone.backups.open(phone.backups.here, file);
            opened++;
          } on NotebookFileException {
            // Refused.
          }
        }
      }
    }
    // Or nothing would have been tried.
    expect(opened, greaterThan(50));
  });

  test("doesn't let a planted notebook replace files that are here", () async {
    final pdf = await File(await phone.pdfs.pathOf(hostileId(2))).readAsBytes();
    // Another notebook that says it has the PDF of the one here.
    final files = contents();
    final notebook = jsonDecode(
      utf8.decode(files['notebooks/$biology.json']!),
    ) as Map<String, Object?>;
    final other = hostileId(77);
    final manifest = jsonDecode(
      utf8.decode(files['manifest.json']!),
    ) as Map<String, Object?>;
    ((manifest['notebooks']! as List<Object?>).single!
            as Map<String, Object?>)['id'] =
        other;
    File(p.join(phone.folder.path, 'Fake.pdf')).writeAsStringSync('Not it');
    plant({
      'manifest.json': jsonBytes(manifest),
      'notebooks/$other.json': jsonBytes({...notebook, 'id': other}),
      'copies.json': jsonBytes({hostileId(2): 'Fake.pdf'}),
    });
    final place = phone.backups.here;
    final backup = await phone.backups.open(
      place,
      (await place.backups()).first,
    );

    try {
      await phone.backups.restore(
        backup,
        {other},
        existing: ExistingNotebooks.replace,
        withSettings: false,
      );
    } catch (_) {
      // Refused, by the database at the latest.
    }

    expect(
      await File(await phone.pdfs.pathOf(hostileId(2))).readAsBytes(),
      pdf,
    );
    expect(await phone.titles(), contains('Biology'));
    expect(await phone.linesIn(biology), greaterThan(0));
  });

  test('has no keys, passwords or ways into accounts in it', () async {
    await phone.settings.setFriendsAccount({
      'id': 'me',
      'name': 'Mia',
      'tag': '4821',
      'token': 'the-friends-token',
    });
    await phone.settings.setStudyPlan({
      'pass': 'the-plan-token',
      'unsent': [
        {'proof': 'the-purchase-token'},
      ],
    });
    for (final key in ['drive_backup', 'something_new']) {
      await phone.db.customStatement(
        'INSERT OR REPLACE INTO settings (key, value) VALUES (?, ?)',
        [key, '{"token":"the-$key-token"}'],
      );
    }
    await phone.addNotebook('Physics');
    await phone.backUp();

    for (final MapEntry(key: name, value: bytes) in contents().entries) {
      expect(
        utf8.decode(bytes, allowMalformed: true),
        isNot(contains('-token')),
        reason: name,
      );
    }
  });

  test('lists only files whose name says what they are', () async {
    final files = contents();
    for (final name in [
      'LockIn Z backup\u202Egnp.lockinz',
      'Notes\u200B.lockinz',
      '.hidden.lockinz',
      'photo.png',
      'Notes.lockinz.apk',
    ]) {
      plant(files, name);
      expect(File(phone.pathOf(name)).existsSync(), isTrue);
    }
    Directory(phone.pathOf('Folder.lockinz')).createSync();
    Link(phone.pathOf('Link.lockinz')).createSync('/etc/passwd');

    expect(
      [for (final file in await phone.backups.here.backups()) file.name],
      ['LockIn Z backup 2026-12-25.lockinz'],
    );
    expect(BackupPlace.isBackup('a\ud83d.lockinz'), isFalse);
  });

  test('only takes notes that are said to be the same from a file that is '
      'still its own', () async {
    // Planted in place of the last backup, with the same time.
    final own = File(phone.pathOf(phone.backupNames.single));
    final time = own.lastModifiedSync();
    final files = contents();
    final notebook = jsonDecode(
      utf8.decode(files['notebooks/$biology.json']!),
    ) as Map<String, Object?>;
    final name = phone.backupNames.single;
    plant({
      ...files,
      'notebooks/$biology.json': jsonBytes({...notebook, 'title': 'Hacked'}),
    }, name);
    own.setLastModifiedSync(time);

    await phone.addNotebook('Physics');
    await phone.backUp();

    // It's left alone, and the new one has the real notes.
    expect(phone.backupNames, hasLength(2));
    final (other, _) = (await bringBack(
      phone.backupNames.firstWhere((each) => each != name),
    ))!;
    expect(await other.titles(), unorderedEquals(['Biology', 'Physics']));
  });
}
