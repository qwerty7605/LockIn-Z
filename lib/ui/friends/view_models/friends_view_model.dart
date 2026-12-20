import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/friends_repository.dart';
import '../../../data/services/friends_api.dart';
import '../../../domain/models/friend.dart';
import '../../../domain/models/study_stats.dart';

/// Which totals friends are ranked by.
enum FriendsPeriod {
  today('Today'),
  week('This week'),
  month('This month');

  const FriendsPeriod(this.label);

  final String label;
}

/// Study with friends: joining, requests, and friends' study time, ranked.
class FriendsViewModel extends ChangeNotifier {
  FriendsViewModel({
    required this._friendsRepository,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    unawaited(_load());
  }

  final FriendsRepository _friendsRepository;
  final DateTime Function() _clock;

  /// How often friends' study time is fetched again while it's shown.
  static const refreshEvery = Duration(seconds: 30);

  bool _isLoading = true;
  bool _isBusy = false;
  FriendName? _me;
  FriendsOverview? _overview;
  FriendsProblem? _problem;
  FriendsPeriod _period = FriendsPeriod.week;
  Timer? _refresher;
  bool _isDisposed = false;

  bool get isSetUp => _friendsRepository.isSetUp;
  bool get isLoading => _isLoading;

  /// Whether a change is being sent.
  bool get isBusy => _isBusy;

  /// The user's name and number; null until they join.
  FriendName? get me => _me;
  FriendsOverview? get overview => _overview;

  /// What went wrong last loading friends, if anything.
  FriendsProblem? get problem => _problem;
  FriendsPeriod get period => _period;

  void setPeriod(FriendsPeriod period) {
    _period = period;
    notifyListeners();
  }

  Future<void> _load() async {
    _me = await _friendsRepository.me();
    _isLoading = false;
    if (_isDisposed) return;
    notifyListeners();
    if (_me != null) await refresh();
    _refresher = Timer.periodic(refreshEvery, (_) {
      if (_me != null) unawaited(refresh());
    });
  }

  /// Sends the user's study time and fetches friends'.
  Future<void> refresh() async {
    try {
      await _friendsRepository.sendNow();
      final overview = await _friendsRepository.overview();
      if (_isDisposed) return;
      _overview = overview;
      _me = overview.me.who;
      _problem = null;
    } on FriendsException catch (error) {
      if (_isDisposed) return;
      _problem = error.problem;
      if (error.problem == FriendsProblem.signedOut) {
        _me = null;
        _overview = null;
      }
    }
    if (!_isDisposed) notifyListeners();
  }

  /// Runs [action], then fetches friends again. Throws [FriendsException].
  Future<T> _change<T>(Future<T> Function() action) async {
    _isBusy = true;
    notifyListeners();
    try {
      final result = await action();
      await refresh();
      return result;
    } finally {
      _isBusy = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  Future<void> join(String name) => _change(() async {
    _me = await _friendsRepository.join(name);
  });

  Future<void> rename(String name) => _change(() async {
    _me = await _friendsRepository.rename(name);
  });

  /// Asks the person written as `Name#1234` in [handle] to be friends.
  /// Returns true if they'd asked first, so now they're friends. Throws
  /// [FriendsException] with [FriendsProblem.noOne] if it isn't that form.
  Future<bool> sendRequest(String handle) {
    final parsed = FriendName.parse(handle);
    if (parsed == null) {
      throw const FriendsException(FriendsProblem.noOne);
    }
    return _change(
      () => _friendsRepository.sendRequest(parsed.name, parsed.tag),
    );
  }

  Future<void> accept(String id) =>
      _change(() => _friendsRepository.accept(id));
  Future<void> decline(String id) =>
      _change(() => _friendsRepository.decline(id));
  Future<void> remove(String id) =>
      _change(() => _friendsRepository.remove(id));

  Future<void> leave() async {
    _isBusy = true;
    notifyListeners();
    try {
      await _friendsRepository.leave();
      _me = null;
      _overview = null;
    } finally {
      _isBusy = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  /// The user and their friends, most focus in [period] first.
  List<FriendStudy> get ranking {
    final overview = _overview;
    if (overview == null) return const [];
    return [overview.me, ...overview.friends]
      ..sort((a, b) => secondsOf(b).compareTo(secondsOf(a)));
  }

  /// [study]'s seconds in [period], counting what they sent only if it was
  /// sent in this period.
  int secondsOf(FriendStudy study) {
    final sent = DateTime.tryParse(study.day ?? '');
    if (sent == null) return 0;
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    return switch (_period) {
      FriendsPeriod.today => sent == today ? study.today : 0,
      FriendsPeriod.week =>
        StudyStats.weekStart(sent) == StudyStats.weekStart(today)
            ? study.week
            : 0,
      FriendsPeriod.month =>
        sent.year == today.year && sent.month == today.month ? study.month : 0,
    };
  }

  bool isStudying(FriendStudy study) => study.isStudyingAt(_clock());

  bool isMe(FriendStudy study) => study.who.id == _me?.id;

  @override
  void dispose() {
    _isDisposed = true;
    _refresher?.cancel();
    super.dispose();
  }
}

/// What to tell the user about [problem].
String friendsProblemText(FriendsProblem problem) => switch (problem) {
  FriendsProblem.noServer => "This copy of the app has no server for friends.",
  FriendsProblem.offline => "Can't reach the server. Check the internet.",
  FriendsProblem.badName => "Pick a name of 1 to 24 letters, without #.",
  FriendsProblem.nameFull => 'That name is taken. Try another.',
  FriendsProblem.noOne =>
    'No one has that name and number. Write it like Mia#4821.',
  FriendsProblem.yourself => "That's you!",
  FriendsProblem.tooMany => 'Too many for now. Try again tomorrow.',
  FriendsProblem.signedOut =>
    'The server forgot your name. Join again to pick one.',
  FriendsProblem.failed => 'Something went wrong. Try again.',
};
