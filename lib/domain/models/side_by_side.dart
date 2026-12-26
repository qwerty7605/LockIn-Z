import 'dart:ui';

/// How two notebooks open at once share the screen.
class SideBySideSettings {
  const SideBySideSettings({
    this.share = 0.5,
    this.stackedUpright = true,
    this.stackedSideways = false,
  });

  /// Reads saved settings. Anything missing or damaged falls back to the
  /// default.
  factory SideBySideSettings.fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const SideBySideSettings();
    final share = json['share'];
    return SideBySideSettings(
      share: share is num && share.isFinite
          ? share.toDouble().clamp(leastShare, 1 - leastShare)
          : 0.5,
      stackedUpright: json['stackedUpright'] != false,
      stackedSideways: json['stackedSideways'] == true,
    );
  }

  /// The least of the room each takes, from 0 to 1.
  static const leastShare = 0.2;

  /// How much of the room the first one takes, from 0 to 1.
  final double share;

  /// Whether they're one above the other rather than side by side on a
  /// screen that's higher than wide, and on one that's wider. Until the
  /// user picks, as Android itself splits a screen.
  final bool stackedUpright;
  final bool stackedSideways;

  /// Whether they're one above the other on a screen of [room], if there's
  /// room for that.
  bool stackedOn(Size room) =>
      room.height > room.width ? stackedUpright : stackedSideways;

  SideBySideSettings copyWith({double? share}) => SideBySideSettings(
    share: (share ?? this.share).clamp(leastShare, 1 - leastShare),
    stackedUpright: stackedUpright,
    stackedSideways: stackedSideways,
  );

  /// These settings with the notebooks one above the other, or side by side,
  /// on screens that are as [room] is.
  SideBySideSettings withStacked(bool stacked, {required Size room}) {
    final isUpright = room.height > room.width;
    return SideBySideSettings(
      share: share,
      stackedUpright: isUpright ? stacked : stackedUpright,
      stackedSideways: isUpright ? stackedSideways : stacked,
    );
  }

  Map<String, Object?> toJson() => {
    'share': share,
    'stackedUpright': stackedUpright,
    'stackedSideways': stackedSideways,
  };
}

/// Where two notebooks go on a screen: side by side or one above the other,
/// with a line between them.
class SideBySidePlaces {
  const SideBySidePlaces._({
    required this.isStacked,
    required this.first,
    required this.second,
    required this.canTurn,
  });

  /// Where they go in [room], as [settings] want it if that fits; null when
  /// it's too small for two. While [typing], what's left above the keyboard
  /// of most phones is.
  static SideBySidePlaces? on(
    Size room,
    SideBySideSettings settings, {
    bool typing = false,
  }) {
    final fitsBeside = room.width >= 2 * leastWidth + line;
    final fitsStacked =
        room.height >= 2 * (typing ? leastTypingHeight : leastHeight) + line;
    if (!fitsBeside && !fitsStacked) return null;
    final isStacked = !fitsBeside || fitsStacked && settings.stackedOn(room);
    final (length, least) = isStacked
        ? (room.height - line, leastHeight)
        : (room.width - line, leastWidth);
    final first = clampDouble(length * settings.share, least, length - least);
    return SideBySidePlaces._(
      isStacked: isStacked,
      first: first,
      second: length - first,
      canTurn: fitsBeside && fitsStacked,
    );
  }

  /// The narrowest and the lowest a notebook gets with its buttons still
  /// there and some of its page, in logical pixels.
  static const leastWidth = 296.0;
  static const leastHeight = 264.0;

  /// The lowest both are above a keyboard, where the one being typed in also
  /// has a box to type in.
  static const leastTypingHeight = 360.0;

  /// How thick the line between them is.
  static const line = 20.0;

  /// Whether they're one above the other.
  final bool isStacked;

  /// How wide each is, or how high if they're one above the other.
  final double first;
  final double second;

  /// Whether they fit the other way too.
  final bool canTurn;

  /// How much room there is for both.
  double get length => first + second;

  /// Which one closes if the line between them is let go at [share] of the
  /// room: pushed to less than half of the least it gets. Null if neither.
  NotebookSide? pushedOut(double share) {
    final gone = (isStacked ? leastHeight : leastWidth) / 2;
    return length * share < gone
        ? NotebookSide.first
        : length * (1 - share) < gone
        ? NotebookSide.second
        : null;
  }
}

/// The left or upper one of two notebooks that share the screen, or the
/// other one.
enum NotebookSide { first, second }
