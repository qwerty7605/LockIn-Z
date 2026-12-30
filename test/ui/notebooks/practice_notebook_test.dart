import 'dart:io';
import 'dart:ui' show Offset, Rect;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/handwriting_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/notebook.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/domain/models/text_look.dart';
import 'package:lockin_z/ui/editor/ink/page_image_frame.dart';
import 'package:lockin_z/ui/notebooks/practice_notebook.dart';

import '../../helpers/fonts.dart';
import '../../helpers/handwriting.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late NotebookRepository notebooks;
  late SettingsRepository settings;
  late PracticeNotebook practice;

  setUpAll(loadRealFonts);
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    notebooks = NotebookRepository(db);
    settings = SettingsRepository(db);
    practice = PracticeNotebook(notebooks, settings);
  });
  tearDown(() => db.close());

  Future<List<Notebook>> all() => notebooks.watchNotebooks().first;

  group('in the list of a new user', () {
    test('it is there once, and never comes back by itself', () async {
      await practice.appIsNew();
      // Closing the app before the questions are over doesn't matter.
      practice = PracticeNotebook(notebooks, SettingsRepository(db));
      await practice.addIfNew();
      final made = (await all()).single;
      expect(made.title, 'Getting started');

      await practice.addIfNew();
      expect(await all(), hasLength(1));
      await notebooks.deleteNotebook(made.id);
      await practice.addIfNew();
      expect(await all(), isEmpty);
    });

    test('it is not there for people who had the app before', () async {
      await practice.addIfNew();
      expect(await all(), isEmpty);
    });

    test('it stays away when there are notebooks by then, such as from a '
        'backup', () async {
      await practice.appIsNew();
      final biology = await notebooks.createNotebook('Biology');
      await practice.addIfNew();
      expect((await all()).single.title, 'Biology');
      // Also once those are gone.
      await notebooks.deleteNotebook(biology.id);
      await practice.addIfNew();
      expect(await all(), isEmpty);
    });

    test('it is added the next time if something went wrong', () async {
      await practice.appIsNew();
      await db.customStatement('ALTER TABLE page_texts RENAME TO elsewhere');
      await expectLater(practice.addIfNew(), throwsA(anything));
      // Nothing half done is left behind.
      expect(await all(), isEmpty);

      await db.customStatement('ALTER TABLE elsewhere RENAME TO page_texts');
      await practice.addIfNew();
      expect(await all(), hasLength(1));
    });
  });

  test('Help opens the one there is, and a new one once it is gone', () async {
    final first = await practice.idToOpen();
    expect(await practice.idToOpen(), first);
    await notebooks.moveToBin(first);
    final second = await practice.idToOpen();
    expect(second, isNot(first));
    await notebooks.deleteNotebook(second);
    expect(await practice.idToOpen(), isNot(second));
    expect(await all(), hasLength(1));
  });

  group('what is in it', () {
    late List<(NotebookPage, PageContent)> pages;

    setUp(() async {
      final id = await practice.idToOpen();
      pages = await PageRepository(db).readNotebook(id).toList();
    });

    test('has its pages in order, on plain white paper', () {
      expect(
        [
          for (final (page, content) in pages)
            (
              page.position,
              page.paper.style,
              page.paper.color,
              content.texts.first.content,
            ),
        ],
        [
          for (final (i, title) in const [
            'Welcome to LockIn Z',
            'Try the tools',
            'Where things are',
          ].indexed)
            (i, PaperStyle.blank, PagePaper.white, title),
        ],
      );
    });

    test('stays within the margins, with nothing over anything else', () {
      for (final (page, content) in pages) {
        final inside = Rect.fromLTRB(
          48,
          48,
          page.width - 48 + 0.01,
          page.height - 48,
        );
        final frames = [for (final text in content.texts) text.frame];
        for (final (i, frame) in frames.indexed) {
          final words = content.texts[i].content;
          expect(inside.contains(frame.topLeft), isTrue, reason: words);
          expect(inside.contains(frame.bottomRight), isTrue, reason: words);
          for (final other in frames.skip(i + 1)) {
            expect(frame.overlaps(other), isFalse, reason: words);
          }
        }
        for (final stroke in content.strokes) {
          for (final point in stroke.points) {
            expect(
              inside.contains(Offset(point.x, point.y)),
              isTrue,
              reason: '${stroke.tool} on page ${page.position + 1}',
            );
            if (stroke.tool != StrokeTool.tape) {
              expect(
                frames.where((it) => it.contains(Offset(point.x, point.y))),
                isEmpty,
                reason: '${stroke.tool} on page ${page.position + 1}',
              );
            }
          }
        }
      }
    });

    test('has a list to tick, and an answer under tape', () {
      final (_, first) = pages.first;
      final list = first.texts.last;
      expect([
        for (final (i, _) in list.content.split('\n').indexed) _lookOf(list, i),
      ], everyElement(const LineLook(marker: LineMarker.checkbox)));

      final (_, second) = pages[1];
      final tape = second.strokes.singleWhere(
        (stroke) => stroke.tool == StrokeTool.tape,
      );
      final answer = second.texts.singleWhere(
        (text) => text.content == 'Tokyo',
      );
      final (from, to) = (tape.points.first, tape.points.last);
      expect(from.x, lessThan(answer.x));
      expect(from.y - tape.width / 2, lessThanOrEqualTo(answer.y));
      expect(
        from.y + tape.width / 2,
        greaterThanOrEqualTo(answer.y + answer.height),
      );
      expect(to.x, greaterThan(from.x + 60));
    });

    test('has nothing that looks like handwriting', () async {
      final id = pages.first.$1.notebookId;
      Future<bool> isWritten() =>
          PageRepository(db)
              .hasStrokesOf(id, HandwritingRepository.writingTools);
      expect(await isWritten(), isFalse);
      await writeByHand(db, id);
      expect(await isWritten(), isTrue);
    });

    test('names only what is in the app', () {
      final inApp = [
        for (final file in Directory('lib/ui').listSync(recursive: true))
          if (file is File && !file.path.contains('practice_notebook'))
            file.readAsStringSync(),
        for (final name in ['tool_preferences', 'tool_bar_preferences'])
          File('lib/domain/models/$name.dart').readAsStringSync(),
      ].join();
      final names = {
        for (final (_, content) in pages)
          for (final text in content.texts)
            for (final run in text.look?.runs ?? const <TextRun>[])
              text.content.substring(run.start, run.end),
      };
      expect(
        names,
        containsAll(['Highlighter', 'Eraser', 'Pen', 'Lasso', 'Tape']),
      );
      expect({
        for (final name in names)
          if (!inApp.contains("'$name'")) name,
      }, isEmpty);
    });
  });

  test('it never counts as edited until something is written in it', () async {
    final id = await practice.idToOpen();
    Future<bool> isEdited() async {
      final row = await (db.select(
        db.notebooks,
      )..where((row) => row.id.equals(id))).getSingle();
      return row.updatedAt != row.createdAt;
    }

    expect(await isEdited(), isFalse);
    // Dates are kept to the second.
    await (db.update(db.notebooks)..where((row) => row.id.equals(id))).write(
      NotebooksCompanion(
        createdAt: Value(DateTime.utc(2026, 12, 30)),
        updatedAt: Value(DateTime.utc(2026, 12, 30)),
      ),
    );
    await writeByHand(db, id);
    expect(await isEdited(), isTrue);
  });
}

LineLook _lookOf(PageText text, int line) =>
    (text.look ?? TextLook.plain).line(line);
