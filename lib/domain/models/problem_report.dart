import 'noted_error.dart';

/// Why Android closed the app, where that wasn't the user's doing.
enum ClosingReason {
  crash('It crashed'),
  nativeCrash('It crashed in one of its parts'),
  stuck("It didn't answer any more"),
  noMemory('The device ran out of memory'),
  couldNotStart("It couldn't start"),
  usedTooMuch('It used too much');

  const ClosingReason(this.text);

  final String text;
}

/// A time the app was closed, though the user didn't close it.
typedef AppClosing = ({DateTime at, ClosingReason reason});

/// The device the app runs on, and which app that is.
class DeviceFacts {
  const DeviceFacts({
    required this.system,
    this.model,
    this.appVersion,
    this.updatedAt,
    this.memory,
    this.freeRoom,
    this.closings = const [],
    this.crashes = const [],
  });

  /// Such as `Android 16`.
  final String system;

  /// Such as `Xiaomi 2412DPC0AG`.
  final String? model;

  /// Such as `1.0.0 (2001)`.
  final String? appVersion;

  /// When this version of the app was put on the device.
  final DateTime? updatedAt;

  /// How much memory it has, and how much room is left on it, in bytes.
  final int? memory;
  final int? freeRoom;

  /// When Android closed the app lately, the last time first.
  final List<AppClosing> closings;

  /// What the crashes among those were, as far as the app could tell.
  final List<NotedError> crashes;
}

/// The screen the app shows on: how big it is in points, how big words are
/// on it, 1 being the usual size, and whether the app is dark.
typedef ScreenFacts = ({
  double width,
  double height,
  double wordSize,
  bool isDark,
});

/// What a report tells about the app and the device, for whoever looks into
/// the problem. Nothing in it comes from the user's notes.
class ReportFacts {
  const ReportFacts({
    required this.device,
    required this.screen,
    this.notebooks,
    this.pages,
    this.errors = const [],
  });

  final DeviceFacts device;
  final ScreenFacts screen;

  /// How many there are in the app, as many can make it slow.
  final int? notebooks;
  final int? pages;

  /// The errors the app noted, the last one first.
  final List<NotedError> errors;

  @override
  String toString() {
    final errors = [...device.crashes, ...this.errors]
      ..sort((a, b) => b.at.compareTo(a.at));
    final (:width, :height, :wordSize, :isDark) = screen;
    return [
      if (device.appVersion case final version?)
        'App: $version${switch (device.updatedAt) {
          null => '',
          final at => ', here since ${_day(at)}',
        }}',
      'Device: ${[?device.model, device.system].join(', ')}',
      if ((device.memory, device.freeRoom) case (final memory?, final free?))
        'Memory: ${_gigabytes(memory)}, free space: ${_gigabytes(free)}',
      'Screen: ${width.round()} x ${height.round()}, '
          '${isDark ? 'dark' : 'light'}, '
          'words at ${(wordSize * 100).round()}%',
      if ((notebooks, pages) case (final notebooks?, final pages?))
        'In the app: ${_count(notebooks, 'notebook')}, '
            '${_count(pages, 'page')}',
      if (device.closings.isNotEmpty) ...[
        '',
        'Closed by itself:',
        for (final (:at, :reason) in device.closings)
          '${_minute(at)}: ${reason.text}',
      ],
      if (errors.isNotEmpty) ...[
        '',
        'Errors:',
        for (final error in errors) ...[
          [
            '${_minute(error.at)}: ${error.kind}',
            if (error.code case final code?) ' $code',
            if (error.part case final part?) ' in $part',
            if (error.times > 1) ', ${error.times} times',
          ].join(),
          for (final place in error.places) '  $place',
        ],
      ],
    ].join('\n');
  }

  static String _count(int count, String one) =>
      '$count $one${count == 1 ? '' : 's'}';

  static String _gigabytes(int bytes) =>
      '${(bytes / 1000 / 1000 / 1000).toStringAsFixed(1)} GB';

  static String _day(DateTime time) =>
      '${time.year}-${_two(time.month)}-${_two(time.day)}';

  static String _minute(DateTime time) =>
      '${_day(time)} ${_two(time.hour)}:${_two(time.minute)}';

  static String _two(int number) => '$number'.padLeft(2, '0');
}

/// What the user tells whoever makes the app.
enum FeedbackKind {
  problem('A problem', 'LockIn Z: a problem'),
  idea('An idea', 'LockIn Z: an idea'),
  other('Something else', 'LockIn Z: feedback');

  const FeedbackKind(this.label, this.subject);

  final String label;

  /// What stands above its words, and is an email's subject.
  final String subject;
}

/// The words of the feedback the user sends: what they [wrote], and [facts],
/// if they send those along.
String reportText(
  String wrote,
  ReportFacts? facts, {
  FeedbackKind kind = FeedbackKind.problem,
}) => [
  kind.subject,
  if (wrote.trim() case final words when words.isNotEmpty) ...['', words],
  if (facts != null) ...['', '---', '$facts'],
].join('\n');

/// The most the user can write in a report, in characters.
const longestReport = 2000;
