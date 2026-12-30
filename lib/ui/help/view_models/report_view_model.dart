import 'package:flutter/foundation.dart';

import '../../../data/repositories/problem_repository.dart';
import '../../../data/services/picture_files.dart';
import '../../../domain/models/problem_report.dart';

/// Feedback while the user writes it: a problem, an idea or anything else,
/// in their words, with pictures, and facts about the app and the device, unless they leave those out.
class ReportViewModel extends ChangeNotifier {
  ReportViewModel({required this._problemRepository})
    : _kind = _problemRepository.draft.kind,
      _words = _problemRepository.draft.words,
      _pictures = _problemRepository.draft.pictures;

  final ProblemRepository _problemRepository;

  FeedbackKind _kind;
  String _words;
  List<KeptPicture> _pictures;
  bool? _sendsFacts;
  bool _isPicking = false;
  ReportFacts? _facts;
  Future<void>? _gathering;
  bool _isDisposed = false;

  FeedbackKind get kind => _kind;
  String get words => _words;
  List<KeptPicture> get pictures => _pictures;

  /// Whether facts about the app and the device go along. Only a problem
  /// needs them, unless the user says otherwise.
  bool get sendsFacts => _sendsFacts ?? _kind == FeedbackKind.problem;

  /// Whether pictures the user picked are being read.
  bool get isPicking => _isPicking;

  bool get hasRoomForPictures =>
      _pictures.length < ProblemRepository.mostPictures;

  /// A report without a word helps nobody.
  bool get canSend => _words.trim().isNotEmpty;

  /// Whom the email goes to; null if this build of the app doesn't know.
  String? get reportsTo => _problemRepository.reportsTo;

  /// Everything that's sent, besides the pictures.
  String get text =>
      reportText(_words, sendsFacts ? _facts : null, kind: _kind);

  /// Looks up the facts, for a [screen] like this.
  Future<void> gather(ScreenFacts screen) => _gathering = () async {
    final facts = await _problemRepository.facts(screen);
    if (_isDisposed) return;
    _facts = facts;
    notifyListeners();
  }();

  /// Waits until the facts are there, so that [text] has them.
  Future<void> get ready async => _gathering;

  /// Opens the email app with the report written in it. False if there's
  /// none.
  Future<bool> writeEmail() async {
    await ready;
    return _problemRepository.writeEmail(
      text,
      kind: _kind,
      pictures: _pictures,
    );
  }

  void setKind(FeedbackKind value) {
    _kind = value;
    _keepDraft();
    notifyListeners();
  }

  void setWords(String value) {
    _words = value;
    _keepDraft();
    notifyListeners();
  }

  void setSendsFacts(bool value) {
    _sendsFacts = value;
    notifyListeners();
  }

  /// Has the user pick pictures. Returns how many of them couldn't be read.
  Future<int> addPictures() async {
    if (_isPicking) return 0;
    _isPicking = true;
    notifyListeners();
    try {
      final (:pictures, :failed) = await _problemRepository.pickPictures(
        most: ProblemRepository.mostPictures - _pictures.length,
      );
      _pictures = [..._pictures, ...pictures];
      _keepDraft();
      return failed;
    } finally {
      _isPicking = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  void removePicture(KeptPicture picture) {
    _pictures = [
      for (final each in _pictures)
        if (!identical(each.bytes, picture.bytes)) each,
    ];
    _keepDraft();
    notifyListeners();
  }

  void _keepDraft() => _problemRepository.draft = (
    kind: _kind,
    words: _words,
    pictures: _pictures,
  );

  /// The report is on its way, so the next one starts empty.
  void sent() => _problemRepository.forgetDraft();

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
