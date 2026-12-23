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

  bool _isLoading = true;
  bool _isBusy = false;
  FriendName? _me;
  FriendsOverview? _overview;
  FriendsProblem? _problem;
  FriendsPeriod _period = FriendsPeriod.week;
  bool _sharesSubject = true;

  /// The names more than one friend has, in small letters.
  Set<String> _sharedNames = const {};

  /// Friends as they change, while the screen's up.
  StreamSubscription<FriendsOverview>? _watching;

  /// Rebuilds when the next person stops studying.
  Timer? _studyEnds;
  bool _isDisposed = false;

  bool get isSetUp => _friendsRepository.isSetUp;
  bool get isLoading => _isLoading;

  /// Whether a change is being sent.
  bool get isBusy => _isBusy;

  /// The user's name and code; null until they join.
  FriendName? get me => _me;
  FriendsOverview? get overview => _overview;

  /// What went wrong last loading friends, if anything.
  FriendsProblem? get problem => _problem;
  FriendsPeriod get period => _period;

  /// Whether friends see which subject the user is studying.
  bool get sharesSubject => _sharesSubject;

  Future<void> setSharesSubject(bool value) async {
    _sharesSubject = value;
    notifyListeners();
    try {
      await _friendsRepository.setSharesSubject(value);
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'friends',
        ),
      );
    }
  }

  void setPeriod(FriendsPeriod period) {
    _period = period;
    notifyListeners();
  }

  Future<void> _load() async {
    _sharesSubject = await _friendsRepository.sharesSubject();
    _me = await _friendsRepository.me();
    _isLoading = false;
    if (_isDisposed) return;
    notifyListeners();
    if (_me != null) _watch();
  }

  /// Shows friends as they change: the server sends changes as they happen
  /// while the screen's up.
  void _watch() {
    _watching ??= _friendsRepository.watchOverview().listen(
      _show,
      onError: (Object error) {
        if (error is FriendsException) _showProblem(error.problem);
      },
    );
  }

  void _stopWatching() {
    unawaited(_watching?.cancel());
    _watching = null;
  }

  /// Closes the live connection while the app isn't on screen.
  void appPaused() => _stopWatching();

  /// Opens it again when the app's back.
  void appResumed() {
    if (_me != null && !_isDisposed) _watch();
  }

  void _show(FriendsOverview overview) {
    if (_isDisposed) return;
    _overview = overview;
    _me = overview.me.who;
    _problem = null;
    final names = <String>{};
    _sharedNames = {
      for (final friend in overview.friends)
        if (!names.add(friend.who.name.toLowerCase()))
          friend.who.name.toLowerCase(),
    };
    _rebuildWhenStudyEnds();
    notifyListeners();
  }

  void _showProblem(FriendsProblem problem) {
    if (_isDisposed) return;
    _problem = problem;
    if (problem == FriendsProblem.signedOut) {
      _me = null;
      _overview = null;
      _stopWatching();
    }
    notifyListeners();
  }

  /// Fetches friends again.
  Future<void> refresh() async {
    try {
      _show(await _friendsRepository.refreshOverview());
    } on FriendsException catch (error) {
      _showProblem(error.problem);
    }
  }

  /// Rebuilds when the next person's focus ends, so they stop showing as
  /// studying.
  void _rebuildWhenStudyEnds() {
    _studyEnds?.cancel();
    final overview = _overview;
    if (overview == null) return;
    final now = _clock();
    DateTime? next;
    for (final study in [overview.me, ...overview.friends]) {
      final until = study.studyingUntil;
      if (until != null &&
          until.isAfter(now) &&
          (next == null || until.isBefore(next))) {
        next = until;
      }
    }
    if (next == null) return;
    _studyEnds = Timer(
      next.difference(now) + const Duration(milliseconds: 500),
      () {
        if (_isDisposed) return;
        _rebuildWhenStudyEnds();
        notifyListeners();
      },
    );
  }

  /// Runs [action], then fetches friends again. Throws [FriendsException].
  Future<T> _change<T>(Future<T> Function() action) async {
    _isBusy = true;
    notifyListeners();
    try {
      final result = await action();
      // After joining, this starts showing friends as they change.
      if (_me != null) _watch();
      await refresh();
      return result;
    } finally {
      _isBusy = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  /// Joins as [name] with [code], or a number the server picks if that's
  /// empty. Returns false if the server gave them another code, as one from
  /// before codes could be picked does. Throws [FriendsException].
  Future<bool> join(String name, String code) async {
    final tag = code.trim().isEmpty ? null : _codeFrom(code);
    _checkName(name);
    return _change(() async {
      final me = _me = await _friendsRepository.join(name, tag: tag);
      return tag == null || me.tag == tag;
    });
  }

  /// Changes the user's name and code, with answers like [join]'s.
  Future<bool> rename(String name, String code) async {
    final tag = _codeFrom(code);
    _checkName(name);
    return _change(() async {
      final me = _me = await _friendsRepository.rename(name, tag: tag);
      return me.tag == tag;
    });
  }

  /// Asks the person with [name] and [code] to be friends. Returns true if
  /// they'd asked first, so now they're friends. Throws [FriendsException].
  Future<bool> sendRequest(String name, String code) async {
    final tag = _codeFrom(code);
    _checkName(name);
    return _change(() => _friendsRepository.sendRequest(name.trim(), tag));
  }

  void _checkName(String name) {
    if (name.trim().isEmpty) {
      throw const FriendsException(FriendsProblem.badName);
    }
  }

  String _codeFrom(String code) =>
      FriendName.cleanTag(code) ??
      (throw const FriendsException(FriendsProblem.badCode));

  Future<void> accept(String id) =>
      _change(() => _friendsRepository.accept(id));
  Future<void> decline(String id) =>
      _change(() => _friendsRepository.decline(id));
  Future<void> remove(String id) =>
      _change(() => _friendsRepository.remove(id));

  Future<void> leave() async {
    _isBusy = true;
    notifyListeners();
    _stopWatching();
    try {
      await _friendsRepository.leave();
      _me = null;
      _overview = null;
      _studyEnds?.cancel();
    } on FriendsException {
      // Still sharing, so keep showing friends.
      _watch();
      rethrow;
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

  /// Whether another friend has the name of [study]'s, so only their codes
  /// tell them apart.
  bool hasNamesake(FriendStudy study) =>
      !isMe(study) && _sharedNames.contains(study.who.name.toLowerCase());

  @override
  void dispose() {
    _isDisposed = true;
    _stopWatching();
    _studyEnds?.cancel();
    super.dispose();
  }
}

/// What to tell the user about [problem].
String friendsProblemText(FriendsProblem problem) => switch (problem) {
  FriendsProblem.noServer => "This copy of the app has no server for friends.",
  FriendsProblem.offline => "Can't reach the server. Check the internet.",
  FriendsProblem.badName => 'A name is 1 to 24 letters, without #.',
  FriendsProblem.nameFull => 'That name is taken. Try another.',
  FriendsProblem.badCode => 'A code is 3 to 5 letters or numbers, like PH1.',
  FriendsProblem.codeTaken =>
    'Someone already has that name and code. Try another code.',
  FriendsProblem.noOne =>
    'No one has that name and code. Check both with your friend.',
  FriendsProblem.yourself => "That's you!",
  FriendsProblem.tooMany => 'Too many for now. Try again later.',
  FriendsProblem.signedOut =>
    'The server forgot your name. Join again to pick one.',
  FriendsProblem.failed => 'Something went wrong. Try again.',
};
