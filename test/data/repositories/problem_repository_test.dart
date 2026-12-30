import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/problem_repository.dart';
import 'package:lockin_z/data/services/picture_bytes.dart';
import 'package:lockin_z/domain/models/noted_error.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/domain/models/problem_report.dart';

import '../../helpers/images.dart';
import '../../helpers/photos.dart';
import '../../helpers/problems.dart';

const _screen = (width: 400.0, height: 800.0, wordSize: 1.0, isDark: false);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late MemoryErrorLog log;
  late FakeDeviceInfo device;
  late FakePhotoPicker picker;
  var now = DateTime(2026, 12, 27, 14, 30);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    log = MemoryErrorLog();
    device = FakeDeviceInfo();
    picker = FakePhotoPicker();
    now = DateTime(2026, 12, 27, 14, 30);
  });
  tearDown(() => db.close());

  ProblemRepository repository() => ProblemRepository(
    db,
    log: log,
    device: device,
    picker: picker,
    now: () => now,
  );

  Future<List<NotedError>> errorsOf(ProblemRepository problems) async =>
      (await problems.facts(_screen)).errors;

  final stack = StackTrace.fromString(
    '#0      save (package:lockin_z/editor.dart:12:3)',
  );

  group('an error', () {
    test(
      'is noted with its kind, its place and what the phone calls it',
      () async {
        final problems = repository()
          ..note(StateError('a'), stack, part: 'editor')
          ..note(PlatformException(code: 'not_picked'), null)
          ..note(
            const FileSystemException('No room', '/a/b', OSError('Full', 28)),
            null,
          );

        final errors = await errorsOf(problems);

        expect(errors.map((error) => error.kind), [
          'FileSystemException',
          'PlatformException',
          'StateError',
        ]);
        expect(errors.map((error) => error.code), ['28', 'not_picked', null]);
        expect(errors.last.part, 'editor');
        expect(errors.last.places, ['save (editor.dart:12)']);
        expect(errors.last.at, now);
      },
    );

    test('of the database is noted by its own kind and number', () async {
      final problems = repository();
      try {
        await db.customStatement(
          "INSERT INTO settings (key, value) VALUES ('a', NULL)",
        );
      } catch (error, stack) {
        problems.note(error, stack);
      }

      final error = (await errorsOf(problems)).single;

      expect(error.kind, 'SqliteException');
      expect(int.parse(error.code!) & 0xFF, 19);
    });

    test('that comes again is counted, not kept twice', () async {
      final problems = repository();
      for (var i = 0; i < 3; i++) {
        now = now.add(const Duration(minutes: 1));
        problems.note(StateError('$i'), stack);
      }
      problems
        ..note(ArgumentError('b'), stack)
        ..note(StateError('again'), stack);

      final errors = await errorsOf(problems);

      expect(errors.map((error) => (error.kind, error.times)), [
        ('StateError', 4),
        ('ArgumentError', 1),
      ]);
      expect(errors.first.at, now);
    });

    test('takes the place of the oldest when there are many', () async {
      final problems = repository();
      for (var i = 0; i < 500; i++) {
        problems.note(
          StateError('a'),
          StackTrace.fromString('#0      f (package:lockin_z/a.dart:$i:1)'),
        );
      }

      final errors = await errorsOf(problems);

      expect(errors, hasLength(20));
      expect(errors.first.places, ['f (a.dart:499)']);
      expect(errors.last.places, ['f (a.dart:480)']);
    });
  });

  group('the file', () {
    testWidgets('is written once for many errors, a moment after them', (
      tester,
    ) async {
      final problems = repository();
      for (var i = 0; i < 100; i++) {
        problems.note(StateError('$i'), stack);
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(log.writes, 0);
      await tester.pump(const Duration(seconds: 2));
      expect(log.writes, 1);
      final written = jsonDecode(log.text!) as List;
      expect(written.single['times'], 100);

      await tester.pump(const Duration(minutes: 1));
      expect(log.writes, 1);
      problems.note(StateError('later'), stack);
      await tester.pump(const Duration(seconds: 2));
      expect(log.writes, 2);
    });

    testWidgets('brings back the errors of before the app was opened', (
      tester,
    ) async {
      repository()
        ..note(StateError('a'), stack)
        ..note(ArgumentError('b'), stack);
      await tester.pump(const Duration(seconds: 3));

      // The app is closed, and opened the next day.
      now = now.add(const Duration(days: 1));
      repository().note(StateError('c'), stack);
      await tester.pump(const Duration(seconds: 3));

      expect(jsonDecode(log.text!), [
        containsPair('kind', 'ArgumentError'),
        allOf(containsPair('kind', 'StateError'), containsPair('times', 2)),
      ]);
    });

    test('forgets errors after a month', () async {
      log.text = jsonEncode([
        NotedError(
          kind: 'OldError',
          at: now.subtract(const Duration(days: 31)),
        ),
        NotedError(
          kind: 'NewError',
          at: now.subtract(const Duration(days: 29)),
        ),
      ]);

      final errors = await errorsOf(repository());

      expect(errors.map((error) => error.kind), ['NewError']);
    });

    test("that can't be read or has something else changes nothing", () async {
      for (final text in ['{}', '5', '["a", null, {"kind": 7}]']) {
        log.text = text;
        final problems = repository()..note(StateError('a'), stack);
        expect(await errorsOf(problems), hasLength(1), reason: text);
      }
      log.error = const FileSystemException('Gone');
      final problems = repository()..note(StateError('a'), stack);
      expect(await errorsOf(problems), hasLength(1));
    });

    testWidgets("that can't be written makes no error of its own", (
      tester,
    ) async {
      log.error = const FileSystemException('Full');
      final problems = repository()..note(StateError('a'), stack);
      await tester.pump(const Duration(seconds: 5));
      expect(log.writes, 0);

      // It's written once there's room again.
      log.error = null;
      problems.note(StateError('b'), stack);
      await tester.pump(const Duration(seconds: 5));
      expect(log.writes, 1);
    });
  });

  test('notes every error in the app, besides what is done with it', () async {
    final onError = FlutterError.onError;
    final onUnhandled = PlatformDispatcher.instance.onError;
    addTearDown(() {
      FlutterError.onError = onError;
      PlatformDispatcher.instance.onError = onUnhandled;
    });
    final shown = <Object>[];
    FlutterError.onError = (details) => shown.add(details.exception);
    PlatformDispatcher.instance.onError = null;
    final problems = repository()..noteAll();

    FlutterError.reportError(
      FlutterErrorDetails(
        exception: StateError('a'),
        stack: stack,
        library: 'planner',
      ),
    );
    FlutterError.reportError(
      FlutterErrorDetails(exception: ArgumentError('b'), silent: true),
    );
    // As most of the app's own code tells one, without saying where it is.
    FlutterError.reportError(
      FlutterErrorDetails(exception: UnsupportedError('d'), stack: stack),
    );
    // Dart shows it too, as nothing else took it.
    expect(
      PlatformDispatcher.instance.onError!(RangeError('c'), stack),
      isFalse,
    );

    expect(shown, hasLength(3));
    final errors = await errorsOf(problems);
    expect(errors.map((error) => (error.kind, error.part)), [
      ('RangeError', null),
      ('UnsupportedError', null),
      ('StateError', 'planner'),
    ]);
  });

  group('the facts', () {
    test('have the phone, the screen and how much is in the app', () async {
      await NotebookRepository(db).createNotebook('Private');
      await NotebookRepository(db).createNotebook('Also private');

      final facts = await repository().facts(_screen);

      expect(facts.device, FakeDeviceInfo.somePhone);
      expect(facts.screen, _screen);
      expect(facts.notebooks, 2);
      expect(facts.pages, 2);
      expect('$facts', isNot(contains('rivate')));
      expect(await repository().appVersion(), '1.0.0 (2001)');
    });

    test("are there even if the phone doesn't answer", () async {
      device.error = PlatformException(code: 'gone');
      final problems = repository();

      final facts = await problems.facts(_screen);

      expect(facts.device.system, isNotEmpty);
      expect(facts.errors.single.kind, 'PlatformException');
      expect(facts.errors.single.part, 'problems');
      expect(await problems.appVersion(), isNull);
    });
  });

  group('pictures', () {
    late Directory folder;

    setUp(() {
      folder = Directory.systemTemp.createTempSync('problem_repository_test');
      addTearDown(() => folder.deleteSync(recursive: true));
    });

    String file(String name, List<int> bytes) =>
        (File('${folder.path}/$name')..writeAsBytesSync(bytes)).path;

    test('come without what their files tell, and their copies go', () async {
      final photo = photoWithDetails();
      expect(latin1.decode(photo), contains('Secret Phone'));
      picker.chosen = [file('a.jpg', photo)];

      final (:pictures, :failed) = await repository().pickPictures(most: 3);

      expect(failed, 0);
      expect(pictures.single.format, ImageFormat.jpeg);
      expect(
        latin1.decode(pictures.single.bytes),
        isNot(contains('Secret Phone')),
      );
      expect(headerOf(pictures.single.bytes), isNotNull);
      expect(picker.forgotten, picker.chosen);
    });

    test('that are too many or no pictures are left out', () async {
      final good = photoWithDetails();
      picker
        ..givesMore = true
        ..chosen = [
          file('a.jpg', good),
          file('b.jpg', utf8.encode('not a picture')),
          file('c.jpg', good),
        ];

      final (:pictures, :failed) = await repository().pickPictures(most: 2);

      expect(pictures, hasLength(1));
      expect(failed, 1);
      expect(picker.forgotten, picker.chosen);
    });
  });

  test('a report half written is there until it is sent', () {
    final problems = repository();
    final picture = (
      bytes: Uint8List(1),
      format: ImageFormat.png,
      width: 1,
      height: 1,
    );
    problems.draft = (
      kind: FeedbackKind.idea,
      words: 'It',
      pictures: [picture],
    );
    expect(problems.draft.words, 'It');
    problems.forgetDraft();
    expect(problems.draft.words, isEmpty);
    expect(problems.draft.pictures, isEmpty);
  });
}
