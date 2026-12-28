import 'dart:async';
import 'dart:io';

import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:drift/native.dart' show SqliteException;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;

import '../../domain/models/noted_error.dart';
import '../../domain/models/problem_report.dart';
import '../database/app_database.dart';
import '../services/device_info.dart';
import '../services/email_app.dart';
import '../services/error_log.dart';
import '../services/photo_picker.dart';
import '../services/picture_files.dart';

/// Notes what goes wrong in the app, on the device, for a report the user
/// may send. Nothing here sends anything by itself.
class ProblemRepository {
  ProblemRepository(
    this._db, {
    ErrorLog? log,
    this._device = const DeviceInfo(),
    PhotoPicker? picker,
    this._pictures = const PictureFiles(),
    this._email = const EmailApp(),
    String reportsTo = const String.fromEnvironment('REPORTS_TO'),
    this._now = DateTime.now,
  }) : _log = log ?? ErrorLog(),
       _picker = picker ?? PhotoPicker(),
       reportsTo = _address.hasMatch(reportsTo) ? reportsTo : null;

  /// The most errors kept, for how long, and how long they wait to be
  /// written: one that comes again with every frame is written once.
  static const _most = 20;
  static const _keptFor = Duration(days: 30);
  static const _pause = Duration(seconds: 2);

  /// The most pictures in a report.
  static const mostPictures = 3;

  static final _address = RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$');

  final AppDatabase _db;
  final ErrorLog _log;
  final DeviceInfo _device;
  final PhotoPicker _picker;
  final PictureFiles _pictures;
  final EmailApp _email;
  final DateTime Function() _now;

  /// The email address of whoever makes the app; null if this build has
  /// none. It's built in like the AI server's address, as this code is
  /// public and spammers read public code.
  final String? reportsTo;

  /// The errors noted, the last one last.
  final _errors = <NotedError>[];
  Future<void>? _reading;
  Timer? _writing;

  /// The feedback being written, for when the user looks at something else in
  /// the app before they send it.
  ({FeedbackKind kind, String words, List<KeptPicture> pictures}) draft =
      _emptyDraft;

  static const _emptyDraft = (
    kind: FeedbackKind.problem,
    words: '',
    pictures: <KeptPicture>[],
  );

  void forgetDraft() => draft = _emptyDraft;

  /// From now on, notes every error in the app that nothing else deals with,
  /// besides what's done with it already.
  void noteAll() {
    final report = FlutterError.onError;
    FlutterError.onError = (details) {
      report?.call(details);
      // Such as a website's picture that's gone.
      if (details.silent) return;
      final part = details.library;
      note(
        details.exception,
        details.stack,
        // It's called that when nobody said where it was.
        part: part == 'Flutter framework' ? null : part,
      );
    };
    final dispatcher = PlatformDispatcher.instance;
    final unhandled = dispatcher.onError;
    dispatcher.onError = (error, stack) {
      note(error, stack);
      return unhandled?.call(error, stack) ?? false;
    };
  }

  /// Notes [error], which happened in [part] of the app: its kind, and where
  /// in the code. What it says isn't kept, not even here.
  void note(Object error, StackTrace? stack, {String? part}) {
    try {
      final (cause, places) = switch (error) {
        // The database works on a thread of its own.
        DriftRemoteException(:final remoteCause, :final remoteStackTrace) => (
          remoteCause,
          [...placesIn(stack), ...placesIn(remoteStackTrace)],
        ),
        _ => (error, placesIn(stack)),
      };
      _add(
        NotedError(
          kind:
              NotedError.codeName('${cause.runtimeType}') ?? 'An unnamed error',
          code: _codeOf(cause),
          part: NotedError.codeName(part),
          places: places.take(NotedError.mostPlaces).toList(),
          at: _now(),
        ),
      );
      _writing ??= Timer(_pause, () {
        _writing = null;
        unawaited(_write());
      });
    } catch (_) {
      // An error about an error would never end.
    }
  }

  /// What the phone calls [error], if that's a number or a name in the code.
  static String? _codeOf(Object error) => switch (error) {
    PlatformException(:final code) when _codeWord.hasMatch(code) => code,
    SqliteException(:final extendedResultCode) => '$extendedResultCode',
    FileSystemException(osError: OSError(:final errorCode)) ||
    SocketException(osError: OSError(:final errorCode)) => '$errorCode',
    _ => null,
  };

  static final _codeWord = RegExp(r'^[A-Za-z0-9_\-]{1,40}$');

  void _add(NotedError error) {
    final at = _errors.indexWhere(error.isLike);
    _errors.add(at < 0 ? error : _errors.removeAt(at).plus(error));
    if (_errors.length > _most) _errors.removeAt(0);
  }

  Future<void> _write() async {
    try {
      await (_reading ??= _read());
      await _log.write([for (final error in _errors) error.toJson()]);
    } catch (_) {
      // Such as a full phone. They're still noted until the app closes.
    }
  }

  /// Puts the errors of before the app was opened with those since, if they
  /// can be read.
  Future<void> _read() async {
    final Object? json;
    try {
      json = await _log.read();
    } catch (_) {
      return;
    }
    final oldest = _now().subtract(_keptFor);
    final kept = [
      if (json is List<Object?>)
        for (final each in json.take(_most))
          if (NotedError.fromJson(each) case final error?
              when error.at.isAfter(oldest))
            error,
    ];
    final since = [..._errors];
    _errors.clear();
    for (final error in [...kept, ...since]) {
      _add(error);
    }
  }

  /// The version of the app; null if it can't be known.
  Future<String?> appVersion() async => (await _deviceFacts()).appVersion;

  Future<DeviceFacts> _deviceFacts() async {
    try {
      return await _device.facts();
    } catch (error, stack) {
      note(error, stack, part: 'problems');
      return DeviceFacts(system: Platform.operatingSystem);
    }
  }

  /// What a report tells besides the user's words, on a [screen] like this.
  Future<ReportFacts> facts(ScreenFacts screen) async {
    await (_reading ??= _read());
    final device = await _deviceFacts();
    int? notebooks;
    int? pages;
    try {
      final counts = await _db
          .customSelect(
            'SELECT (SELECT COUNT(*) FROM notebooks) AS notebooks, '
            '(SELECT COUNT(*) FROM pages) AS pages',
          )
          .getSingle();
      notebooks = counts.read<int>('notebooks');
      pages = counts.read<int>('pages');
    } catch (error, stack) {
      note(error, stack, part: 'problems');
    }
    return ReportFacts(
      device: device,
      screen: screen,
      notebooks: notebooks,
      pages: pages,
      errors: _errors.reversed.toList(),
    );
  }

  /// Opens the email app with a report to [reportsTo] written in it, which
  /// the user sends there. False if there's no email app.
  Future<bool> writeEmail(
    String text, {
    FeedbackKind kind = FeedbackKind.problem,
    required List<KeptPicture> pictures,
  }) async => switch (reportsTo) {
    final address? => await _email.write(
      to: address,
      subject: kind.subject,
      text: text,
      pictures: [
        for (final (i, picture) in pictures.indexed)
          (pictureName(picture, i), picture.bytes),
      ],
    ),
    null => false,
  };

  /// What a report's picture at [index] is called.
  static String pictureName(KeptPicture picture, int index) =>
      'Picture ${index + 1}.${picture.format.extension}';

  /// Has the user pick at most [most] pictures for a report. Each comes
  /// without what its file tells besides, such as where a photo was taken.
  /// Also says how many couldn't be read.
  Future<({List<KeptPicture> pictures, int failed})> pickPictures({
    required int most,
  }) async {
    final paths = await _picker.choosePhotos(most: most);
    final pictures = <KeptPicture>[];
    var failed = 0;
    // Some phones let them pick more.
    for (final path in paths.take(most)) {
      try {
        pictures.add(await _pictures.read(path));
      } on ImageImportException {
        failed++;
      }
    }
    for (final path in paths) {
      await _picker.forget(path);
    }
    return (pictures: pictures, failed: failed);
  }
}
