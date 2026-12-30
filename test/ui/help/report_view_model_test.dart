import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/problem_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/ui/help/view_models/help_view_model.dart';
import 'package:lockin_z/ui/help/view_models/report_view_model.dart';

import '../../helpers/photos.dart';
import '../../helpers/problems.dart';

/// Gives no pictures until [answer] completes.
class _SlowPicker extends FakePhotoPicker {
  final answer = Completer<List<String>>();
  int timesAsked = 0;

  @override
  Future<List<String>> choosePhotos({required int most}) {
    timesAsked++;
    return answer.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const screen = (width: 400.0, height: 800.0, wordSize: 1.3, isDark: true);
  late AppDatabase db;
  late ProblemRepository problems;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    problems = someProblems(db);
  });
  tearDown(() => db.close());

  test('the text waits for the facts, and follows the screen', () async {
    final report = ReportViewModel(problemRepository: problems)
      ..setWords('It broke');
    addTearDown(report.dispose);
    expect(report.text, 'LockIn Z: a problem\n\nIt broke');

    unawaited(report.gather(screen));
    await report.ready;
    expect(report.text, contains('Screen: 400 x 800, dark, words at 130%'));

    // The device is turned.
    await report.gather((width: 800, height: 400, wordSize: 1, isDark: true));
    expect(report.text, contains('Screen: 800 x 400, dark, words at 100%'));
  });

  test('pictures are picked once at a time', () async {
    final picker = _SlowPicker();
    problems = someProblems(db, picker: picker);
    final report = ReportViewModel(problemRepository: problems);
    addTearDown(report.dispose);

    final first = report.addPictures();
    expect(report.isPicking, isTrue);
    expect(await report.addPictures(), 0);
    expect(picker.timesAsked, 1);

    picker.answer.complete(const []);
    expect(await first, 0);
    expect(report.isPicking, isFalse);
  });

  test('a screen closed too soon hears of nothing any more', () async {
    final picker = _SlowPicker();
    problems = someProblems(db, picker: picker);
    final report = ReportViewModel(problemRepository: problems);
    final gathering = report.gather(screen);
    final picking = report.addPictures();
    report.dispose();
    HelpViewModel(
      settingsRepository: SettingsRepository(db),
      problemRepository: problems,
    ).dispose();

    picker.answer.complete(const []);
    await gathering;
    await picking;
    await pumpEventQueue();
  });
}
