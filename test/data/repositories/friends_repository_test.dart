import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/friends_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/repositories/subject_repository.dart';
import 'package:lockin_z/data/services/friends_api.dart';
import 'package:lockin_z/domain/models/friend.dart';
import 'package:lockin_z/domain/models/study_timer.dart';
import 'package:lockin_z/domain/models/subject.dart';

import '../../helpers/friends.dart';

void main() {
  late AppDatabase db;
  late SettingsRepository settings;
  late FakeFriendsServer server;
  late FriendsRepository friends;
  final now = DateTime(2026, 12, 20, 15);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    settings = SettingsRepository(db);
    server = FakeFriendsServer();
    friends = FriendsRepository(
      settings,
      server.api(),
      clock: () => now,
      checkEvery: const Duration(milliseconds: 30),
      retryDelays: const [Duration(milliseconds: 10)],
    );
  });
  tearDown(() async {
    friends.dispose();
    await db.close();
  });

  test('joins, keeps the name here, and sends study time', () async {
    expect(await friends.me(), isNull);
    await settings.changeStudyTimer(
      (_) => StudyTimer(
        endsAt: now.toUtc().add(const Duration(minutes: 20)),
        focusLog: const {'2026-12-14': 600, '2026-12-20': 1200},
      ),
    );

    final me = await friends.join('Mia');

    expect(me.handle, 'Mia#4821');
    expect((await friends.me())?.handle, 'Mia#4821');
    await friends.sendNow();
    expect(server.statuses.last, {
      'studyingUntil': now
          .toUtc()
          .add(const Duration(minutes: 20))
          .millisecondsSinceEpoch,
      'today': 1200,
      'week': 1800,
      'month': 1800,
      'total': 1800,
      'day': '2026-12-20',
    });
    // The token isn't in backups.
    expect(
      (await settings.userSettings()).toString(),
      isNot(contains('secret')),
    );
  });

  test('joins with a code, and changes it', () async {
    server.taken.add('mia#CATS');
    expect((await friends.join('Mia', tag: 'PH1')).handle, 'Mia#PH1');
    Matcher throwsProblem(FriendsProblem problem) => throwsA(
      isA<FriendsException>().having((e) => e.problem, 'problem', problem),
    );

    await expectLater(
      friends.rename('Mia', tag: 'CATS'),
      throwsProblem(FriendsProblem.codeTaken),
    );
    expect((await friends.me())?.handle, 'Mia#PH1');
    await expectLater(
      friends.join('Mia', tag: 'CATS'),
      throwsProblem(FriendsProblem.codeTaken),
    );

    expect((await friends.rename('Mia', tag: 'DOGS')).handle, 'Mia#DOGS');
    expect((await friends.me())?.handle, 'Mia#DOGS');
    // Still the same person to the server.
    expect((await friends.overview()).me.who.handle, 'Mia#DOGS');
  });

  test("sends the subject's name while studying, unless the user says "
      'not to', () async {
    final subjects = SubjectRepository(db);
    final math = await subjects.save(
      const Subject(id: '', name: 'Math', color: 0xFF1E5BD8),
    );
    friends.dispose();
    friends = FriendsRepository(
      settings,
      server.api(),
      subjects: subjects,
      clock: () => now,
    );
    final studying = StudyTimer(
      endsAt: now.toUtc().add(const Duration(minutes: 20)),
      subjectId: math.id,
    );
    await settings.changeStudyTimer((_) => studying);
    await friends.join('Mia');

    await friends.sendNow();
    expect(server.statuses.last['subject'], 'Math');

    // Not on a break.
    await friends.sendStatus(
      StudyTimer(
        phase: TimerPhase.shortBreak,
        endsAt: now.toUtc().add(const Duration(minutes: 5)),
        subjectId: math.id,
      ),
    );
    expect(server.statuses.last.containsKey('subject'), isFalse);

    await friends.setSharesSubject(false);
    expect(await friends.sharesSubject(), isFalse);
    await friends.sendStatus(studying);
    expect(server.statuses.last.containsKey('subject'), isFalse);
    expect(server.statuses.last['studyingUntil'], isNotNull);
  });

  test('forgets the name when the server has', () async {
    await friends.join('Mia');
    server.forgetsUser = true;

    await expectLater(
      friends.overview(),
      throwsA(
        isA<FriendsException>().having(
          (e) => e.problem,
          'problem',
          FriendsProblem.signedOut,
        ),
      ),
    );
    expect(await friends.me(), isNull);
  });

  group('live', () {
    Map<String, Object?> leo({DateTime? studyingUntil}) => {
      'id': 'leo',
      'name': 'Leo',
      'tag': '1234',
      'studyingUntil': studyingUntil?.millisecondsSinceEpoch,
      'today': 600,
      'week': 600,
      'month': 600,
      'total': 600,
      'day': '2026-12-20',
    };

    /// Waits until [done], for up to two seconds.
    Future<void> until(bool Function() done) async {
      for (var i = 0; i < 200 && !done(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(done(), isTrue);
    }

    /// Joins, then waits for joining's study time to be sent.
    Future<void> join() async {
      await friends.join('Mia');
      await until(() => server.paths.contains('/v1/friends/status'));
    }

    test('shows changes as the server sends them, and sends the study time '
        'down the connection', () async {
      server.overview = {
        'friends': [leo()],
        'incoming': <Object?>[],
        'outgoing': <Object?>[],
      };
      await join();
      final overviews = <FriendsOverview>[];
      final watching = friends.watchOverview().listen(overviews.add);
      addTearDown(watching.cancel);

      await until(() => overviews.isNotEmpty);
      // What changed while it was closed, then everything to show.
      expect(server.liveSent.map((m) => m['type']), ['status', 'overview']);
      expect(overviews.last.friends.single.isStudyingAt(now), isFalse);

      // Leo starts studying.
      server.push({
        'type': 'study',
        'study': leo(studyingUntil: now.add(const Duration(minutes: 25))),
      });
      await until(() => overviews.last.friends.single.isStudyingAt(now));

      final requests = server.paths.length;
      await friends.sendNow();
      expect(server.liveSent.last['type'], 'status');
      final refreshed = await friends.refreshOverview();
      expect(refreshed.friends.single.who.name, 'Leo');
      expect(server.liveSent.last['type'], 'overview');
      // Both went down the connection, not as requests.
      expect(server.paths, hasLength(requests));
    });

    test('opens the connection again when it drops', () async {
      await join();
      final overviews = <FriendsOverview>[];
      final watching = friends.watchOverview().listen(overviews.add);
      addTearDown(watching.cancel);
      await until(() => overviews.isNotEmpty);
      final first = server.sockets.single;

      // As when the phone changes networks.
      first.drop();

      await until(() => overviews.length >= 2);
      expect(server.sockets.single, isNot(first));
    });

    test('keeps trying while offline', () async {
      await join();
      server.offline = true;
      final overviews = <FriendsOverview>[];
      final problems = <Object>[];
      final watching = friends.watchOverview().listen(
        overviews.add,
        onError: problems.add,
      );
      addTearDown(watching.cancel);

      await until(() => problems.length >= 2);
      expect(
        problems.first,
        isA<FriendsException>().having(
          (e) => e.problem,
          'problem',
          FriendsProblem.offline,
        ),
      );
      server.offline = false;
      await until(() => overviews.isNotEmpty);
      expect(server.sockets, hasLength(1));
    });

    test('forgets the name when the server closes the connection for '
        'that', () async {
      await join();
      final problems = <Object>[];
      final overviews = <FriendsOverview>[];
      final watching = friends.watchOverview().listen(
        overviews.add,
        onError: problems.add,
      );
      addTearDown(watching.cancel);
      await until(() => overviews.isNotEmpty);

      server.sockets.single.drop(FriendsApi.signedOutCode);

      await until(() => problems.isNotEmpty);
      expect(
        problems.single,
        isA<FriendsException>().having(
          (e) => e.problem,
          'problem',
          FriendsProblem.signedOut,
        ),
      );
      await until(() => server.sockets.isEmpty);
      expect(await friends.me(), isNull);
    });

    test("fetches friends now and then if the server can't keep a "
        'connection', () async {
      server.noLive = true;
      await join();
      final overviews = <FriendsOverview>[];
      final watching = friends.watchOverview().listen(overviews.add);
      addTearDown(watching.cancel);

      await until(() => overviews.length >= 2);
      expect(server.sockets, isEmpty);
      await friends.sendNow();
      expect(server.paths.last, '/v1/friends/status');
    });

    test('closes the connection when nothing watches', () async {
      await join();
      final overviews = <FriendsOverview>[];
      final watching = friends.watchOverview().listen(overviews.add);
      await until(() => overviews.isNotEmpty);
      expect(server.sockets, hasLength(1));

      await watching.cancel();

      expect(server.sockets, isEmpty);
      // The study time goes as a request again.
      await friends.sendNow();
      expect(server.paths.last, '/v1/friends/status');
    });
  });
}
