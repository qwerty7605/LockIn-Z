import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/friends_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/friends_api.dart';
import 'package:lockin_z/domain/models/study_timer.dart';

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
    friends = FriendsRepository(settings, server.api(), clock: () => now);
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
}
