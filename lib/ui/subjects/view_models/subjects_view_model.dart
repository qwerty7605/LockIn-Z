import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/subject_repository.dart';
import '../../../domain/models/subject.dart';
import '../../core/color_choice.dart';

/// The user's subjects, to add, rename, recolor, reorder and delete.
class SubjectsViewModel extends ChangeNotifier {
  SubjectsViewModel(this._repository) {
    _subscription = _repository.watchSubjects().listen((subjects) {
      _subjects = subjects;
      _isLoading = false;
      notifyListeners();
    }, onError: _report);
  }

  final SubjectRepository _repository;
  late final StreamSubscription<List<Subject>> _subscription;
  List<Subject> _subjects = const [];
  bool _isLoading = true;

  List<Subject> get subjects => _subjects;
  bool get isLoading => _isLoading;
  bool get canAdd => _subjects.length < Subject.maxSubjects;

  /// A color no subject has yet, if there's one left.
  int get nextColor {
    final used = {for (final subject in _subjects) subject.color};
    for (final color in choiceColors) {
      if (!used.contains(color)) return color;
    }
    return choiceColors[_subjects.length % choiceColors.length];
  }

  /// Saves [subject], a new one if its ID is empty.
  Future<Subject> save(Subject subject) => _repository.save(subject);

  Future<void> delete(String id) => _repository.delete(id);

  /// Moves the subject at [from] to [to].
  void move(int from, int to) {
    if (from == to || from < 0 || from >= _subjects.length) return;
    final subjects = [..._subjects];
    subjects.insert(to.clamp(0, subjects.length - 1), subjects.removeAt(from));
    _subjects = subjects;
    notifyListeners();
    unawaited(_repository.move(from, to).catchError(_report));
  }

  static void _report(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'subjects',
      ),
    );
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
