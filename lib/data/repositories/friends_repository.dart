import 'dart:async';
import 'dart:convert';

import '../../domain/models/friend.dart';
import '../../domain/models/outside_values.dart';
import '../../domain/models/study_stats.dart';
import '../../domain/models/study_timer.dart';
import '../services/friends_api.dart';
import 'settings_repository.dart';
import 'subject_repository.dart';

/// Study with friends: the user's name and code, friend requests, and the
/// study time friends share. Only the study timer's totals, whether
/// it's running and the subject's name, if the user lets it, are shared,
/// never notes.
class FriendsRepository {
  FriendsRepository(
    this._settings,
    this._api, {
    this._subjects,
    DateTime Function()? clock,
    this.checkEvery = const Duration(minutes: 1),
    this.retryDelays = const [
      Duration(seconds: 1),
      Duration(seconds: 2),
      Duration(seconds: 5),
      Duration(seconds: 10),
      Duration(seconds: 30),
      Duration(minutes: 1),
    ],
  }) : _clock = clock ?? DateTime.now;

  final SettingsRepository _settings;
  final SubjectRepository? _subjects;
  final FriendsApi _api;
  final DateTime Function() _clock;
  StreamSubscription<StudyTimer>? _timerSubscription;
  Timer? _sendTimer;
  _LiveFriends? _live;

  /// How often friends are fetched while [watchOverview] is listened to, if
  /// the server can't keep a live connection.
  final Duration checkEvery;

  /// How long to wait before opening a live connection again, after each
  /// failed try in a row; the last one repeats.
  final List<Duration> retryDelays;

  /// Whether the app has a server for it.
  bool get isSetUp => _api.isSetUp;

  /// How long after the timer changes its status is sent.
  static const sendDelay = Duration(seconds: 2);

  /// The user's name and code, if they've joined on this device.
  Future<FriendName?> me() async =>
      FriendName.fromJson(await _settings.friendsAccount());

  Future<String?> _token() async => switch (await _settings.friendsAccount()) {
    {'token': final String token} => token,
    _ => null,
  };

  /// Joins with [name] and the code [tag], or a number the server picks if
  /// there's none, and sends the study time so far.
  Future<FriendName> join(String name, {String? tag}) async {
    final json = await _api.call(
      '/v1/friends/join',
      body: {'name': name, 'tag': ?tag},
    );
    final me = FriendName.fromJson(json);
    if (me == null || json['token'] is! String) {
      throw const FriendsException(FriendsProblem.failed);
    }
    await _settings.setFriendsAccount(json);
    unawaited(_sendNow());
    return me;
  }

  /// Changes the user's name and code. The server may answer with another
  /// code, if it's from before they could be picked.
  Future<FriendName> rename(String name, {required String tag}) async {
    final json = await _signedIn(
      (token) => _api.call(
        '/v1/friends/name',
        token: token,
        body: {'name': name, 'tag': tag},
      ),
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

  /// Friends, requests and study times, again whenever they change, for as
  /// long as it's listened to. Meanwhile a live connection stays open and
  /// the server sends changes down it, or, if the server can't keep one,
  /// they're fetched every [checkEvery]. Errors are [FriendsException]s;
  /// after any but [FriendsProblem.signedOut] and [FriendsProblem.noServer]
  /// it keeps trying.
  Stream<FriendsOverview> watchOverview() {
    _live?.stop();
    final live = _live = _LiveFriends(this);
    return live.overviews.stream;
  }

  /// Fetches friends again: down the live connection if [watchOverview]
  /// has one open, so the answer comes in order with the changes it sends.
  /// Throws [FriendsException].
  Future<FriendsOverview> refreshOverview() => _live?.refresh() ?? overview();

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
    _live?.stop();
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
  /// It goes down the live connection if one's open.
  Future<void> sendStatus(StudyTimer timer) async {
    final status = await _statusOf(timer);
    if (_live?.send({'type': 'status', ...status}) ?? false) return;
    await _signedIn(
      (token) => _api.call('/v1/friends/status', token: token, body: status),
    );
  }

  Future<Map<String, Object?>> _statusNow() async =>
      _statusOf(await _settings.watchStudyTimer().first);

  /// Whether friends see which subject the user is studying.
  Future<bool> sharesSubject() => _settings.shareSubject();

  Future<void> setSharesSubject(bool value) async {
    await _settings.setShareSubject(value);
    await _sendNow();
  }

  Future<Map<String, Object?>> _statusOf(StudyTimer timer) async {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    final stats = StudyStats(timer.focusLog);
    final endsAt = timer.endsAt;
    final studying =
        timer.phase == TimerPhase.focus &&
        endsAt != null &&
        endsAt.isAfter(now);
    String? subject;
    if ((studying, timer.subjectId, _subjects)
        case (true, final id?, final subjects?)
        when await _settings.shareSubject()) {
      for (final each in await subjects.subjects()) {
        if (each.id == id) subject = each.name;
      }
    }
    return {
      'studyingUntil': studying ? endsAt.millisecondsSinceEpoch : null,
      'subject': ?subject,
      'today': stats.secondsOn(today),
      'week': stats.secondsInWeekOf(today),
      'month': stats.secondsInMonthOf(today),
      'total': stats.totalSeconds,
      'day': StudyStats.dayKey(today),
    };
  }

  /// Runs [call] with the user's token. If the server forgot the user,
  /// forgets the name here too.
  Future<T> _signedIn<T>(Future<T> Function(String token) call) async {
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
    _live?.stop();
    _sendTimer?.cancel();
    unawaited(_timerSubscription?.cancel());
  }
}

/// Keeps [FriendsRepository.watchOverview] up to date while it's listened
/// to: through a live connection, or by fetching friends now and then if
/// the server can't keep one.
class _LiveFriends {
  _LiveFriends(this._friends);

  final FriendsRepository _friends;
  late final overviews = StreamController<FriendsOverview>(
    onListen: () => unawaited(_connect()),
    onCancel: stop,
  );
  LiveSocket? _socket;
  StreamSubscription<String>? _messages;

  /// The next try at connecting, or the next fetch.
  Timer? _next;
  FriendsOverview? _latest;

  /// Failed tries at connecting since the last that worked.
  var _tries = 0;
  var _isConnecting = false;

  /// Whether friends are fetched now and then, since the server can't keep
  /// a live connection.
  var _isChecking = false;
  var _isStopped = false;

  /// Refreshes waiting for the overview they asked for.
  final _waiting = <Completer<FriendsOverview>>[];

  Future<void> _connect() async {
    if (_isStopped || _isConnecting || _socket != null) return;
    _next?.cancel();
    _isConnecting = true;
    final LiveSocket? socket;
    try {
      socket = await _friends._signedIn(_friends._api.openLive);
    } on FriendsException catch (error) {
      _isConnecting = false;
      if (_isStopped) return;
      overviews.addError(error);
      if (error.problem != FriendsProblem.signedOut &&
          error.problem != FriendsProblem.noServer) {
        _tryAgainLater();
      }
      return;
    }
    _isConnecting = false;
    if (_isStopped) {
      await socket?.close();
      return;
    }
    if (socket == null) {
      // The server can't keep a live connection: fetch now and then.
      _isChecking = true;
      _next = Timer.periodic(_friends.checkEvery, (_) => unawaited(_check()));
      await _check();
      return;
    }
    _socket = socket;
    _messages = socket.messages.listen(
      _received,
      onError: (Object _) {},
      onDone: _closed,
    );
    // Anything that changed while it was closed, then everything to show.
    final status = await _friends._statusNow();
    send({'type': 'status', ...status});
    send({'type': 'overview'});
  }

  void _tryAgainLater() {
    final delays = _friends.retryDelays;
    final delay = delays[_tries < delays.length ? _tries : delays.length - 1];
    _tries++;
    _next = Timer(delay, () => unawaited(_connect()));
  }

  Future<void> _check() async {
    try {
      _show(await _friends.overview());
    } on FriendsException catch (error) {
      if (_isStopped) return;
      overviews.addError(error);
      if (error.problem == FriendsProblem.signedOut) _next?.cancel();
    }
  }

  void _received(String text) {
    final Object? json;
    try {
      json = safeJson(jsonDecode(text));
    } on FormatException {
      return;
    }
    switch (json) {
      case {'type': 'overview'}:
        final overview = FriendsOverview.fromJson(json);
        if (overview == null) return;
        _tries = 0;
        _show(overview);
        for (final waiting in _waiting) {
          waiting.complete(overview);
        }
        _waiting.clear();
      case {'type': 'study', 'study': final Object? study}:
        final latest = _latest;
        final one = FriendStudy.fromJson(study);
        if (latest != null && one != null) _show(latest.withStudy(one));
    }
  }

  void _show(FriendsOverview overview) {
    _latest = overview;
    if (!_isStopped) overviews.add(overview);
  }

  void _closed() {
    final code = _socket?.closeCode;
    _socket = null;
    _messages = null;
    if (_isStopped) return;
    if (code == FriendsApi.signedOutCode) {
      unawaited(_friends._settings.setFriendsAccount(null));
      overviews.addError(const FriendsException(FriendsProblem.signedOut));
      return;
    }
    // Dropped, as when the phone changes networks: open it again.
    _tryAgainLater();
  }

  /// Sends [message] down the live connection. False if none is open.
  bool send(Map<String, Object?> message) {
    final socket = _socket;
    if (socket == null) return false;
    try {
      socket.send(jsonEncode(message));
      return true;
    } on StateError {
      // It closed just now.
      return false;
    }
  }

  Future<FriendsOverview> refresh() async {
    if (_socket != null) {
      final waiting = Completer<FriendsOverview>();
      _waiting.add(waiting);
      if (send({'type': 'overview'})) {
        try {
          return await waiting.future.timeout(FriendsApi.timeout);
        } on TimeoutException {
          // Ask directly instead.
        }
      }
      _waiting.remove(waiting);
    }
    final overview = await _friends.overview();
    _show(overview);
    // The internet's back: no need to wait for the next try.
    if (!_isChecking && _next != null) unawaited(_connect());
    return overview;
  }

  void stop() {
    if (_isStopped) return;
    _isStopped = true;
    if (identical(_friends._live, this)) _friends._live = null;
    _next?.cancel();
    unawaited(_messages?.cancel());
    unawaited(_socket?.close());
    _socket = null;
    final latest = _latest;
    for (final waiting in _waiting) {
      if (latest != null) {
        waiting.complete(latest);
      } else {
        waiting.completeError(const FriendsException(FriendsProblem.offline));
      }
    }
    _waiting.clear();
    unawaited(overviews.close());
  }
}
