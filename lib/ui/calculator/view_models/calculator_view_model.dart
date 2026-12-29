import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/settings_repository.dart';
import '../../../domain/models/calculation.dart';
import '../../../domain/models/window_place.dart';
import '../../core/try_or_tell.dart';

/// A sum and what it came to.
typedef Worked = ({String sum, String result});

/// The calculator, which floats over the whole app: what's typed and worked
/// out in it, until the app closes, and where its window is. What it works out
/// can go on the page of the notebook that's open.
class CalculatorViewModel extends ChangeNotifier {
  CalculatorViewModel({required this._settingsRepository});

  final SettingsRepository _settingsRepository;

  static const _mostHistory = 20;

  /// Where its window is until the user moves it.
  static const startPlace = WindowPlace(x: 0, width: 280, height: 420);

  WindowPlace? _place;
  bool _isOpen = false;
  bool _touchedLast = false;
  bool _disposed = false;

  String _sum = '';
  bool _degrees = true;
  bool _hasMore = false;
  bool _showsHistory = false;

  /// Whether what's shown is a result, so a digit starts anew.
  bool _isResult = false;
  String? _error;

  /// The last sum with its result, which can be put on the page.
  Worked? _worked;

  final _history = <Worked>[];

  /// The open notebooks, the one touched last at the end, with what puts text
  /// on the page.
  final _pages = <Object, ValueChanged<String>>{};

  bool get isOpen => _isOpen;
  WindowPlace get place => _place ?? startPlace;

  /// What's typed, or the last result.
  String get sum => _sum;

  /// Why it can't be worked out.
  String? get error => _error;

  /// Whether angles are in degrees rather than radians.
  bool get degrees => _degrees;

  /// Whether it has the buttons for sines, logarithms and the like.
  bool get hasMore => _hasMore;

  /// What was worked out last, newest first.
  List<Worked> get history => List.unmodifiable(_history);

  /// Whether that shows instead of the buttons.
  bool get showsHistory => _showsHistory && _history.isNotEmpty;

  /// Whether a notebook is open to put what's worked out in.
  bool get canInsert => _pages.isNotEmpty;

  /// Shows its window, as it was when it was last closed.
  Future<void> open() async {
    _touchedLast = true;
    if (_isOpen) return;
    if (_place == null) {
      try {
        _place = await _settingsRepository.calculatorWindow(startPlace);
      } catch (error, stackTrace) {
        reportError(error, stackTrace);
      }
      if (_disposed) return;
    }
    _isOpen = true;
    notifyListeners();
  }

  void close() {
    if (!_isOpen) return;
    _isOpen = false;
    _showsHistory = false;
    notifyListeners();
  }

  /// Says whether the calculator was touched, or something else in the app.
  void touched({required bool here}) => _touchedLast = here;

  /// Closes it if it was touched last, as Back does. Returns whether it did.
  bool goBack() {
    if (!_isOpen || !_touchedLast) return false;
    close();
    return true;
  }

  void setPlace(WindowPlace value) {
    if (value == _place) return;
    _place = value;
    notifyListeners();
    unawaited(
      _settingsRepository.setCalculatorWindow(value).catchError(reportError),
    );
  }

  void type(String symbol) {
    final startsAnew = _isResult && RegExp(r'^[0-9.√πe(a-z]').hasMatch(symbol);
    _set(startsAnew ? symbol : '$_sum$symbol');
  }

  /// Opens a bracket, or closes the open one when there's something in it.
  void bracket() {
    final open = '('.allMatches(_sum).length - ')'.allMatches(_sum).length;
    final closes = open > 0 && RegExp(r'[0-9.)πe%!²]$').hasMatch(_sum);
    type(closes ? ')' : '(');
  }

  void deleteLast() =>
      _set(_sum.replaceFirst(RegExp(r'((a?(sin|cos|tan)|log|ln)\(|.)$'), ''));

  void clear() => _set('');

  void _set(String sum) {
    if (sum.length > mostSumLetters) return;
    _sum = sum;
    _isResult = false;
    _error = null;
    _worked = null;
    notifyListeners();
  }

  /// What it comes to so far; null while it isn't finished, or is only a
  /// number.
  String? get preview {
    if (_isResult || !RegExp(r'[^0-9.,]').hasMatch(_sum)) return null;
    try {
      return formatResult(calculate(_sum, degrees: _degrees));
    } on CalculationException {
      return null;
    }
  }

  void equals() {
    if (_sum.isEmpty || _isResult) return;
    try {
      final result = formatResult(calculate(_sum, degrees: _degrees));
      final worked = _worked = (sum: _sum, result: result);
      _history.insert(0, worked);
      if (_history.length > _mostHistory) _history.removeLast();
      _sum = result;
      _isResult = true;
      _error = null;
    } on CalculationException catch (error) {
      _error = error.message;
    }
    notifyListeners();
  }

  void setDegrees(bool value) {
    _degrees = value;
    notifyListeners();
  }

  void setMore(bool value) {
    _hasMore = value;
    notifyListeners();
  }

  void showHistory(bool value) {
    _showsHistory = value;
    notifyListeners();
  }

  /// Goes on with the result of [worked]: in the sum, or instead of it.
  void use(Worked worked) {
    _showsHistory = false;
    final continues = RegExp(r'[+−×÷^(√]$').hasMatch(_sum);
    _set(continues ? '$_sum${worked.result}' : worked.result);
  }

  /// What there is to copy: the result.
  String get result => preview ?? _sum;

  /// Has the notebook [owner] be the one [insert] is for, as it was opened or
  /// touched last. [put] puts text on its page.
  void pageTouched(Object owner, ValueChanged<String> put) {
    final could = canInsert;
    _pages.remove(owner);
    _pages[owner] = put;
    // It may be while the screen is being built.
    if (!could && _isOpen) scheduleMicrotask(_tell);
  }

  /// The notebook [owner] closed.
  void pageClosed(Object owner) {
    if (_pages.remove(owner) == null) return;
    if (!canInsert && _isOpen) scheduleMicrotask(_tell);
  }

  void _tell() {
    if (!_disposed) notifyListeners();
  }

  /// Puts the sum and its result on the page.
  void insert() {
    if (_sum.isEmpty || _pages.isEmpty) return;
    final worked = _worked;
    final preview = this.preview;
    _pages.values.last(
      worked != null
          ? '${worked.sum} = ${worked.result}'
          : preview == null
          ? _sum
          : '$_sum = $preview',
    );
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
