import 'dart:async';

import '../../domain/models/friend.dart';
import '../../domain/models/study_stats.dart';
import '../../domain/models/study_timer.dart';
import '../services/friends_api.dart';
import 'settings_repository.dart';

/// Study with friends: the user's name and number, friend requests, and
/// the study time friends share. Only the study timer's totals and whether
/// it's running are shared, never notes.
class FriendsRepository {
  FriendsRepository(this._settings, this._api, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final SettingsRepository _settings;
  final FriendsApi _api;
  final DateTime Function() _clock;
  StreamSubscription<StudyTimer>? _timerSubscription;
  Timer? _sendTimer;

  /// Whether the app has a server for it.
  bool get isSetUp => _api.isSetUp;

  /// How long after the timer changes its status is sent.
  static const sendDelay = Duration(seconds: 2);

  /// The user's name and number, if they've joined on this device.
  Future<FriendName?> me() async =>
      FriendName.fromJson(await _settings.friendsAccount());

  Future<String?> _token() async => switch (await _settings.friendsAccount()) {
    {'token': final String token} => token,
    _ => null,
  };

  /// Joins with [name], gets a number, and sends the study time so far.
  Future<FriendName> join(String name) async {
    final json = await _api.call('/v1/friends/join', body: {'name': name});
    final me = FriendName.fromJson(json);
    if (me == null || json['token'] is! String) {
      throw const FriendsException(FriendsProblem.failed);
    }
    await _settings.setFriendsAccount(json);
    unawaited(_sendNow());
    return me;
  }

  /// Changes the user's name; the number may change with it.
  Future<FriendName> rename(String name) async {
    final json = await _signedIn(
      (token) =>
          _api.call('/v1/friends/name', token: token, body: {'name': name}),
    );
    final account = {...?await _settings.friendsAccount(), ...json};
    await _settings.setFriendsAccount(account);
    return FriendName.fromJson(account)!;
  }

  Future<FriendsOverview> overview() async {
    final json = await _signedIn(
      (token) => _api.call('/v1/friends', token: token),
    );
    return FriendsOverview.fromJson(json) ??
        (throw const FriendsException(FriendsProblem.failed));
  }

  /// Asks [name]#[tag] to be friends. Returns true if they'd asked first,
  /// so now they are.
  Future<bool> sendRequest(String name, String tag) async {
    final json = await _signedIn(
      (token) => _api.call(
        '/v1/friends/request',
        token: token,
        body: {'name': name, 'tag': tag},
      ),
    );
    return json['friends'] == true;
  }

  Future<void> accept(String id) => _signedIn(
    (token) => _api.call('/v1/friends/accept', token: token, body: {'id': id}),
  );

  /// Declines or cancels a request.
  Future<void> decline(String id) => _signedIn(
    (token) => _api.call('/v1/friends/decline', token: token, body: {'id': id}),
  );

  Future<void> remove(String id) => _signedIn(
    (token) => _api.call('/v1/friends/remove', token: token, body: {'id': id}),
  );

  /// Deletes the user's name and friends from the server.
  Future<void> leave() async {
    await _signedIn(
      (token) => _api.call('/v1/friends/leave', token: token, body: {}),
    );
    await _settings.setFriendsAccount(null);
  }

  /// Sends whether the study timer is running and its totals, whenever it
  /// changes, while the user has joined.
  void startSyncing() {
    _timerSubscription ??= _settings.watchStudyTimer().listen((_) {
      _sendTimer?.cancel();
      _sendTimer = Timer(sendDelay, () => unawaited(_sendNow()));
    });
  }

  /// Sends the study timer's state now, if the user has joined. Problems
  /// are left for the next time.
  Future<void> sendNow() => _sendNow();

  Future<void> _sendNow() async {
    try {
      if (await _token() == null) return;
      final timer = await _settings.watchStudyTimer().first;
      await sendStatus(timer);
    } on FriendsException {
      // Offline, most likely: the next change or visit sends it.
    }
  }

  /// Sends [timer]'s state: when the focus running ends, and its totals.
  Future<void> sendStatus(StudyTimer timer) async {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    final stats = StudyStats(timer.focusLog);
    final endsAt = timer.endsAt;
    final studying =
        timer.phase == TimerPhase.focus &&
        endsAt != null &&
        endsAt.isAfter(now);
    await _signedIn(
      (token) => _api.call(
        '/v1/friends/status',
        token: token,
        body: {
          'studyingUntil': studying ? endsAt.millisecondsSinceEpoch : null,
          'today': stats.secondsOn(today),
          'week': stats.secondsInWeekOf(today),
          'month': stats.secondsInMonthOf(today),
          'total': stats.totalSeconds,
          'day': StudyStats.dayKey(today),
        },
      ),
    );
  }

  /// Runs [call] with the user's token. If the server forgot the user,
  /// forgets the name here too.
  Future<Map<String, Object?>> _signedIn(
    Future<Map<String, Object?>> Function(String token) call,
  ) async {
    final token = await _token();
    if (token == null) throw const FriendsException(FriendsProblem.signedOut);
    try {
      return await call(token);
    } on FriendsException catch (error) {
      if (error.problem == FriendsProblem.signedOut) {
        await _settings.setFriendsAccount(null);
      }
      rethrow;
    }
  }

  void dispose() {
    _sendTimer?.cancel();
    unawaited(_timerSubscription?.cancel());
  }
}
