import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/database/backup_reader.dart';
import 'package:lockin_z/data/database/notebook_data.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:path/path.dart' as p;

import '../../helpers/backup_phone.dart';
import '../../helpers/hostile_notebook.dart';

int _linesIn(Map<String, Object?> notebook) {
  final pages = notebook['pages']! as List<Object?>;
  return ((pages.first! as Map<String, Object?>)['strokes']! as List).length;
}

void main() {
  late Directory temp;
  late BackupPhone phone;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('backup_reader');
    phone = BackupPhone(
      Directory(p.join(temp.path, 'app')),
      Directory(p.join(temp.path, 'Documents')),
    );
    await phone.addEverything();
  });

  tearDown(() async {
    await phone.db.close();
    await temp.delete(recursive: true);
  });

  Future<List<BackupNotebook>> read([Map<String, String> earlier = const {}]) =>
      BackupReader(phone.db)
          .read(earlier: earlier, folder: temp.path, withAudio: {hostileId(4)});

  Future<String> printOfBiology() async =>
      (await read()).firstWhere((each) => each.id == hostileId(1)).print;

  test('reads every notebook, those in Recently deleted too', () async {
    final chemistry = await phone.addNotebook('Chemistry');
    await phone.delete(chemistry.id);

    final notebooks = await read();

    expect(
      [for (final each in notebooks) (each.title, each.isDeleted)],
      [('Biology', false), ('Chemistry', true)],
    );
  });

  test('writes notebooks as notebook files hold them', () async {
    final [biology] = await read();

    final bytes = await File(biology.path!).readAsBytes();

    expect(jsonDecode(utf8.decode(bytes)), await phone.contentOf(hostileId(1)));
    // And they're read back like any other.
    expect(NotebookData.fromJson(bytes, hostileId(1)).pages, hasLength(2));
  });

  test('writes only the notebooks that changed', () async {
    final chemistry = await phone.addNotebook('Chemistry');
    final before = {for (final each in await read()) each.id: each.print};
    await phone.draw(chemistry.id);

    final notebooks = await read(before);

    expect(
      [for (final each in notebooks) (each.title, each.path != null)],
      [('Biology', false), ('Chemistry', true)],
    );
    expect(notebooks.first.print, before[hostileId(1)]);
    expect(notebooks.last.print, isNot(before[chemistry.id]));
  });

  test('sees every kind of change', () async {
    final db = phone.db;
    final id = hostileId(1);
    final page = hostileId(6);
    final later = DateTime.utc(2026, 12, 26);
    final changes = <String, Future<void> Function()>{
      'a name': () => phone.notebooks.renameNotebook(id, 'Cells'),
      'ink': () => phone.draw(id),
      'less ink': () async => phone.pages.applyChange(
        PageChange(removedStrokes: await phone.pages.getStrokes(page)),
      ),
      'fewer pictures': () async => phone.pages.applyChange(
        PageChange(removedImages: await phone.pages.getImages(page)),
      ),
      'less text': () async => phone.pages.applyChange(
        PageChange(removedTexts: await phone.pages.getTexts(page)),
      ),
      'a bookmark': () => phone.pages.setBookmark(page, 'Here'),
      'the order of pages': () =>
          phone.pages.reorderPages(id, [hostileId(10), hostileId(6)]),
      'a page less': () => phone.pages.deletePage(page),
      'a flashcard': () => db
          .update(db.flashcards)
          .write(FlashcardsCompanion(due: Value(later))),
      'a quiz score': () => db
          .update(db.quizzes)
          .write(const QuizzesCompanion(lastScore: Value(0))),
      'no summary': () => db.delete(db.summaries).go(),
      'no recording': () => db.delete(db.recordings).go(),
    };
    var before = await printOfBiology();
    final seen = {before};
    for (final MapEntry(key: name, value: change) in changes.entries) {
      expect(await printOfBiology(), before, reason: 'before $name');
      await change();
      before = await printOfBiology();
      expect(seen.add(before), isTrue, reason: name);
    }
  });

  test(
    'a notebook drawn in meanwhile is saved as it was at one moment',
    () async {
      final id = hostileId(1);
      // How many lines there were when it was last changed at a time.
      final lines = <Object?, int>{};
      Future<void> note() async {
        final content = await phone.contentOf(id);
        lines[content['updatedAt']] = _linesIn(content);
      }

      await note();
      var isReading = true;
      Future<void> keepDrawing() async {
        while (isReading) {
          await phone.draw(id);
          await note();
        }
      }

      final drawing = keepDrawing();
      for (var i = 0; i < 10; i++) {
        final [biology] = await read();
        final written = jsonDecode(
          utf8.decode(await File(biology.path!).readAsBytes()),
        ) as Map<String, Object?>;
        expect(_linesIn(written), lines[written['updatedAt']]);
        expect(jsonTime(biology.updatedAt), written['updatedAt']);
      }
      isReading = false;
      await drawing;
      expect(lines.length, greaterThan(5));
    },
  );

  group('what tells backups apart', () {
    String of(List<String> pieces) =>
        BackupPrint.of([for (final piece in pieces) utf8.encode(piece)]);

    test('depends on every byte, and where pieces end', () {
      final prints = {
        for (final pieces in [
          <String>[],
          [''],
          ['a'],
          ['b'],
          ['ab'],
          ['ba'],
          ['a', 'b'],
          ['ab', ''],
          ['', 'ab'],
        ])
          of(pieces),
      };
      expect(prints, hasLength(9));
      expect(of(['a', 'b']), of(['a', 'b']));
    });

    test('is kept as JSON', () {
      const print = BackupPrint(notebooks: {'a': '1', 'b': '2'}, rest: '3');

      expect(
        BackupPrint.fromJson(jsonDecode(jsonEncode(print.toJson()))),
        print,
      );
      for (final json in [
        null,
        3,
        <String, Object?>{},
        {'notebooks': 3, 'rest': 'a'},
      ]) {
        expect(BackupPrint.fromJson(json), isNull, reason: '$json');
      }
    });
  });
}
