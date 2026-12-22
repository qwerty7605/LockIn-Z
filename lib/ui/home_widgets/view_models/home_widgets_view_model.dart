import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/home_widget_repository.dart';
import '../../../data/services/home_screen_widget.dart';

export '../../../data/services/home_screen_widget.dart'
    show HomeScreenWidgetKind;

/// The app's home screen widgets, and adding them from the app.
class HomeWidgetsViewModel extends ChangeNotifier {
  HomeWidgetsViewModel({required this._repository}) {
    unawaited(_ask());
  }

  final HomeWidgetRepository _repository;
  bool? _canAdd;
  bool _isDisposed = false;

  /// Whether the phone's home screen adds a widget when asked; null while
  /// it's being asked.
  bool? get canAdd => _canAdd;

  Future<void> _ask() async {
    bool canAdd;
    try {
      canAdd = await _repository.canAdd();
    } on Object {
      canAdd = false;
    }
    if (_isDisposed) return;
    _canAdd = canAdd;
    notifyListeners();
  }

  /// Asks the home screen to add [kind]; the phone asks the user first.
  Future<void> add(HomeScreenWidgetKind kind) => _repository.add(kind);

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
