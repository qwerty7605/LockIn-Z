import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/problem_repository.dart';
import 'package:lockin_z/data/services/device_info.dart';
import 'package:lockin_z/domain/models/problem_report.dart';

import '../helpers/problems.dart';

/// A report goes to someone else, maybe in a group chat. What an error says
/// can hold anything: words of a note, the name of a file, a web address
/// with a key in it. None of that may get in the report, nor in the file the
/// app notes errors in.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  /// What must never be in a report, as each shows up in errors.
  final secrets = [
    'Dear diary, I like Ana',
    'Diary of Leo.pdf',
    'leo.cruz@example.com',
    'https://ai.example.com/v1?token=abc123',
    '/storage/emulated/0/Documents/Diary',
    // Longer than any name a phone gives an error.
    'sk-${'a1B2' * 12}',
    // The key to a plan for the study tools.
    'c0de' * 16,
  ];

  Future<void> expectNoneOf(
    List<String> secrets,
    ProblemRepository problems,
    MemoryErrorLog log,
  ) async {
    final facts = await problems.facts((
      width: 400,
      height: 800,
      wordSize: 1,
      isDark: false,
    ));
    expect(facts.errors, isNotEmpty);
    final report = reportText('It broke', facts);
    await Future<void>.delayed(const Duration(milliseconds: 2100));
    expect(log.text, isNotNull);
    for (final secret in secrets) {
      // Also in parts, such as cut off.
      for (final part in {
        secret,
        secret.substring(0, secret.length ~/ 2),
        secret.substring(secret.length ~/ 2),
      }) {
        expect(report, isNot(contains(part)));
        expect(log.text, isNot(contains(part)));
      }
    }
  }

  test('no error brings what it says into a report', () async {
    final log = MemoryErrorLog();
    final problems = someProblems(db, log: log);
    for (final secret in secrets) {
      final stack = StackTrace.fromString(
        '#0      save (package:lockin_z/editor.dart:12:3)\n'
        '#1      read (file:///Diary/$secret:1:1)\n'
        '$secret\n',
      );
      for (final error in <Object>[
        secret,
        StateError(secret),
        Exception(secret),
        ArgumentError.value(secret, secret, secret),
        AssertionError(secret),
        FormatException(secret, secret, 2),
        TimeoutException(secret),
        FileSystemException(secret, secret, OSError(secret, 2)),
        PathNotFoundException(secret, OSError(secret, 2), secret),
        SocketException(secret, osError: OSError(secret, 7)),
        HttpException(secret, uri: Uri.tryParse(secret)),
        HandshakeException(secret, OSError(secret, 1)),
        MissingPluginException(secret),
        PlatformException(
          code: secret,
          message: secret,
          details: {'words': secret},
          stacktrace: secret,
        ),
        FlutterError(secret),
      ]) {
        problems.note(error, stack);
        // Each on its own too, as only the last few are kept.
        final alone = MemoryErrorLog();
        final facts = await (someProblems(db, log: alone)..note(error, stack))
            .facts((width: 1, height: 1, wordSize: 1, isDark: true));
        expect(facts.errors, hasLength(1));
        expect('$facts', isNot(contains(secret)), reason: '$error');
        expect('$facts', contains('save (editor.dart:12)'));
      }
    }
    await expectNoneOf(secrets, problems, log);
  });

  test('nor does the database, whose errors name all it was given', () async {
    final log = MemoryErrorLog();
    final problems = someProblems(db, log: log);
    for (final secret in secrets) {
      try {
        await db.customInsert(
          "INSERT INTO settings (key, value) VALUES ('$secret', NULL)",
        );
        fail('It took it');
      } catch (error, stack) {
        // So there's something to hide.
        expect('$error', contains(secret));
        problems.note(error, stack);
      }
    }
    await expectNoneOf(secrets, problems, log);
  });

  test('nor does what is around an error, or the name of a notebook', () async {
    final onError = FlutterError.onError;
    final onUnhandled = PlatformDispatcher.instance.onError;
    addTearDown(() {
      FlutterError.onError = onError;
      PlatformDispatcher.instance.onError = onUnhandled;
    });
    FlutterError.onError = (_) {};
    final log = MemoryErrorLog();
    final problems = someProblems(db, log: log)..noteAll();
    for (final secret in secrets) {
      await NotebookRepository(db).createNotebook(secret);
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: StateError(secret),
          stack: StackTrace.current,
          library: 'editor',
          context: ErrorDescription(secret),
          informationCollector: () => [ErrorHint(secret)],
        ),
      );
    }
    await expectNoneOf(secrets, problems, log);
  });

  test('a phone that answers something else gives no more than facts', () {
    final odd = DeviceInfo.read({
      'version': 5,
      'build': 'x',
      'updatedAt': 1 << 62,
      'maker': ['Leo'],
      'model': 'M\u0000\u202E${'x' * 100000}',
      'android': null,
      'memory': -1,
      'freeRoom': 'lots',
      'closings': [
        'x',
        {'at': 'x', 'reason': 4},
        {'at': 5, 'reason': 99},
        {5: 5},
      ],
      'crashes': {'kind': 'x'},
    });
    final text =
        '${ReportFacts(device: odd, screen: (width: 1, height: 1, wordSize: 1, isDark: false))}';
    expect(text, startsWith('Device: M'));
    expect(text.length, lessThan(400));
    expect(text, isNot(matches('[\u0000\u202E]')));
    expect(odd.closings, isEmpty);
    expect(odd.crashes, isEmpty);
  });

  test("the phone's own part keeps no words of an error either", () {
    final crashes = File(
      'android/app/src/main/kotlin/io/github/qwerty7605/lockin_z/Crashes.kt',
    ).readAsStringSync();
    for (final word in [
      '.message',
      'localizedMessage',
      'toString()',
      'stackTraceToString',
    ]) {
      expect(
        crashes.replaceAll('crashes.toString()', ''),
        isNot(contains(word)),
      );
    }
    // Nor does any part of it say whose phone it is.
    final facts = File(
      'android/app/src/main/kotlin/io/github/qwerty7605/lockin_z/DeviceFacts.kt',
    ).readAsStringSync();
    for (final word in [
      'Settings.',
      'SERIAL',
      'getSerial',
      'ANDROID_ID',
      'Build.FINGERPRINT',
      'device_name',
      'AccountManager',
    ]) {
      expect(facts, isNot(contains(word)));
    }
    expect(jsonEncode(facts), contains('Build.MODEL'));
  });

  test("only the free try uses the phone's number, and gives out none", () {
    final code = [
      for (final file in Directory(
        'android/app/src/main/kotlin',
      ).listSync(recursive: true))
        if (file is File && file.readAsStringSync().contains('ANDROID_ID'))
          file,
    ];
    expect(code.single.path, endsWith('FreeTry.kt'));
    expect(
      code.single.readAsStringSync(),
      allOf(contains('getInstance("SHA-256")'), isNot(contains('success(id'))),
    );
  });
}
