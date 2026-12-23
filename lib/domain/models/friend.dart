import 'outside_text.dart';
import 'outside_values.dart';

/// Someone on study with friends: a name, and a code that tells them from
/// others with that name, like Mia#PH1.
class FriendName {
  const FriendName({required this.id, required this.name, required this.tag});

  final String id;
  final String name;

  /// The code: 3 to 5 capital letters or digits.
  final String tag;

  /// What friends add them by, like `Mia#PH1`.
  String get handle => '$name#$tag';

  /// Whether the code is a number, as the server gives who picks none.
  bool get hasGivenTag => RegExp(r'^\d{4}$').hasMatch(tag);

  static FriendName? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final (id, name, tag) = (json['id'], json['name'], json['tag']);
    if (id is! String || name is! String || tag is! String) return null;
    return FriendName(
      id: id,
      name: firstPart(name, _longest),
      tag: firstPart(tag, _longest),
    );
  }

  /// More than the server takes in a name or a subject.
  static const _longest = 100;

  /// [text] as a code, in capitals; null if it can't be one.
  static String? cleanTag(String text) {
    final tag = text.trim();
    return RegExp(r'^[A-Za-z0-9]{3,5}$').hasMatch(tag)
        ? tag.toUpperCase()
        : null;
  }
}

/// A friend's study time, or the user's own, as the server last heard it.
class FriendStudy {
  const FriendStudy({
    required this.who,
    this.studyingUntil,
    this.subject,
    this.today = 0,
    this.week = 0,
    this.month = 0,
    this.total = 0,
    this.day,
    this.updatedAt,
  });

  final FriendName who;

  /// When the focus they're in ends, while they're studying.
  final DateTime? studyingUntil;

  /// The subject they're studying, if they share it.
  final String? subject;

  /// Seconds of focus.
  final int today;
  final int week;
  final int month;
  final int total;

  /// Their local date when they last sent it, `YYYY-MM-DD`.
  final String? day;
  final DateTime? updatedAt;

  bool isStudyingAt(DateTime now) => studyingUntil?.isAfter(now) ?? false;

  static FriendStudy? fromJson(Object? json) {
    final who = FriendName.fromJson(json);
    if (who == null || json is! Map<String, Object?>) return null;
    int seconds(String key) => switch (json[key]) {
      final int value => value,
      _ => 0,
    };
    DateTime? time(String key) => switch (json[key]) {
      // Past this, dates can't be counted.
      final int ms when ms.abs() < 8640000000000000 => safeTime(
        DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
      ),
      _ => null,
    };
    return FriendStudy(
      who: who,
      studyingUntil: time('studyingUntil'),
      subject: switch (json['subject']) {
        final String name when name.trim().isNotEmpty => firstPart(
          name.trim(),
          FriendName._longest,
        ),
        _ => null,
      },
      today: seconds('today'),
      week: seconds('week'),
      month: seconds('month'),
      total: seconds('total'),
      day: json['day'] is String ? json['day']! as String : null,
      updatedAt: time('updatedAt'),
    );
  }
}

/// Everything study with friends shows.
class FriendsOverview {
  const FriendsOverview({
    required this.me,
    this.friends = const [],
    this.incoming = const [],
    this.outgoing = const [],
  });

  final FriendStudy me;
  final List<FriendStudy> friends;

  /// Requests to the user, waiting for them to accept.
  final List<FriendName> incoming;

  /// The user's requests, waiting for the others.
  final List<FriendName> outgoing;

  /// This, with [study] in place of the user's or that friend's study time.
  FriendsOverview withStudy(FriendStudy study) {
    final id = study.who.id;
    return FriendsOverview(
      me: me.who.id == id ? study : me,
      friends: [
        for (final friend in friends) friend.who.id == id ? study : friend,
      ],
      incoming: incoming,
      outgoing: outgoing,
    );
  }

  static FriendsOverview? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final me = FriendStudy.fromJson(json['me']);
    if (me == null) return null;
    List<Object?> list(String key) => switch (json[key]) {
      final List<Object?> items => items,
      _ => const [],
    };
    return FriendsOverview(
      me: me,
      friends: list('friends').map(FriendStudy.fromJson).nonNulls.toList(),
      incoming: list('incoming').map(FriendName.fromJson).nonNulls.toList(),
      outgoing: list('outgoing').map(FriendName.fromJson).nonNulls.toList(),
    );
  }
}
