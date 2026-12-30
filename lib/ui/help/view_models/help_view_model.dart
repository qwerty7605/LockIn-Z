import 'package:flutter/foundation.dart';

import '../../../data/repositories/problem_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../domain/models/help_topic.dart';
import '../../../domain/models/help_topics.dart';

/// Finds the help on what the user looks for.
class HelpViewModel extends ChangeNotifier {
  HelpViewModel({
    required this._settingsRepository,
    required ProblemRepository problemRepository,
  }) {
    problemRepository.appVersion().then((version) {
      if (_isDisposed) return;
      _appVersion = version;
      notifyListeners();
    });
  }

  final SettingsRepository _settingsRepository;
  String _query = '';
  List<HelpTopic> _found = const [];
  String? _appVersion;
  bool _isDisposed = false;

  /// Whether there's anything to look for in what was typed, such as more
  /// than "how do I".
  bool get isSearching => helpWords(_query).isNotEmpty;

  /// The topics on what was typed, the best one first.
  List<HelpTopic> get found => _found;

  /// The app's version; null while it isn't known.
  String? get appVersion => _appVersion;

  void search(String query) {
    _query = query;
    _found = findHelp(helpGroups, query);
    notifyListeners();
  }

  /// Has the guide that new people see show again, once the home screen is
  /// in front, and in the next notebook that opens.
  Future<void> startGuide() => _settingsRepository.startGuide();

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
