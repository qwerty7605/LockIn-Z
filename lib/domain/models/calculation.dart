import 'dart:math' as math;

/// Why something couldn't be worked out, in words for the user.
class CalculationException implements Exception {
  const CalculationException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Works out [sum], such as "2 + 3 × (4 − 1)", as it's written in the
/// calculator. Angles are in degrees unless [degrees] is false. Throws a
/// [CalculationException] if it can't.
double calculate(String sum, {bool degrees = true}) {
  if (sum.length > mostSumLetters) {
    throw const CalculationException("That's too long");
  }
  final value = _Reader(sum, degrees: degrees).read();
  if (value.isNaN) throw const CalculationException("That can't be worked out");
  if (value.isInfinite) throw const CalculationException("That's too large");
  return value;
}

/// The longest sum that's worked out, so reading one always ends soon.
const mostSumLetters = 200;

/// [value] as the calculator shows it: without the tiny errors of working
/// with decimals, such as 0.30000000000000004.
String formatResult(double value) {
  if (value == 0) return '0';
  final size = value.abs();
  if (size >= 1e15 || size < 1e-9) {
    final [digits, power] = value.toStringAsExponential(9).split('e');
    return '${_withoutZeros(digits)}×10^${int.parse(power)}'.replaceAll(
      '-',
      '−',
    );
  }
  var text = value.toStringAsPrecision(12);
  if (text.contains('e')) text = value.toStringAsFixed(0);
  return _withoutZeros(text).replaceAll('-', '−');
}

String _withoutZeros(String number) =>
    number.contains('.') ? number.replaceFirst(RegExp(r'\.?0+$'), '') : number;

/// The names of what's done to a number in brackets, longest first.
const _functions = ['asin', 'acos', 'atan', 'sin', 'cos', 'tan', 'log', 'ln'];

class _Reader {
  _Reader(String sum, {required this.degrees})
    : _sum = sum
          .replaceAll(RegExp(r'[\s,]'), '')
          .replaceAll('*', '×')
          .replaceAll('/', '÷')
          .replaceAll('-', '−');

  final String _sum;
  final bool degrees;
  int _at = 0;

  static const _unfinished = CalculationException('Not finished yet');

  double read() {
    if (_sum.isEmpty) throw _unfinished;
    final value = _added();
    if (_at < _sum.length) {
      throw const CalculationException("That can't be worked out");
    }
    return value;
  }

  bool _take(String symbol) {
    if (!_sum.startsWith(symbol, _at)) return false;
    _at += symbol.length;
    return true;
  }

  double _added() {
    var (:value, :isPercent) = _multiplied();
    if (isPercent) value /= 100;
    while (true) {
      final int sign;
      if (_take('+')) {
        sign = 1;
      } else if (_take('−')) {
        sign = -1;
      } else {
        return value;
      }
      final next = _multiplied();
      // As on phones: 200 + 10% is 220.
      value += sign * (next.isPercent ? value * next.value / 100 : next.value);
    }
  }

  ({double value, bool isPercent}) _multiplied() {
    var (:value, :isPercent) = _signed();
    while (true) {
      final ({double value, bool isPercent}) next;
      final bool divides;
      if (_take('×')) {
        divides = false;
        next = _signed();
      } else if (_take('÷')) {
        divides = true;
        next = _signed();
      } else if (_startsValue) {
        // 2π and 3(4 + 1) multiply too.
        divides = false;
        next = _signed();
      } else {
        return (value: value, isPercent: isPercent);
      }
      if (isPercent) value /= 100;
      isPercent = false;
      final by = next.isPercent ? next.value / 100 : next.value;
      if (divides && by == 0) {
        throw const CalculationException("Can't divide by 0");
      }
      value = divides ? value / by : value * by;
    }
  }

  bool get _startsValue =>
      _at < _sum.length &&
      (RegExp(r'[0-9.(√πe]').hasMatch(_sum[_at]) ||
          _functions.any((name) => _sum.startsWith(name, _at)));

  ({double value, bool isPercent}) _signed() {
    if (_take('−')) {
      final (:value, :isPercent) = _signed();
      return (value: -value, isPercent: isPercent);
    }
    if (_take('+')) return _signed();
    final value = _powered();
    return (value: value, isPercent: _take('%'));
  }

  double _powered() {
    var value = _single();
    while (true) {
      if (_take('!')) {
        value = _factorial(value);
      } else if (_take('²')) {
        value *= value;
      } else {
        break;
      }
    }
    if (!_take('^')) return value;
    // 2^3^2 is 2^9, and −2^2 is −4.
    final negative = _take('−');
    final power = _powered();
    return math.pow(value, negative ? -power : power).toDouble();
  }

  double _single() {
    if (_at >= _sum.length) throw _unfinished;
    if (_take('(')) {
      final value = _added();
      // One at the very end may be left out.
      if (!_take(')') && _at < _sum.length) {
        throw const CalculationException("That can't be worked out");
      }
      return value;
    }
    if (_take('√')) {
      final value = _powered();
      if (value < 0) {
        throw const CalculationException('No root of a number below 0');
      }
      return math.sqrt(value);
    }
    if (_take('π')) return math.pi;
    for (final name in _functions) {
      if (_take(name)) return _function(name, _single());
    }
    if (_take('e')) return math.e;
    final number = RegExp(r'\d+\.?\d*|\.\d+').matchAsPrefix(_sum, _at);
    if (number == null) {
      throw const CalculationException("That can't be worked out");
    }
    _at = number.end;
    return double.parse('0${number[0]}');
  }

  double _function(String name, double value) {
    final angle = degrees ? value * math.pi / 180 : value;
    final back = degrees ? 180 / math.pi : 1;
    switch (name) {
      case 'sin':
        return _clean(math.sin(angle));
      case 'cos':
        return _clean(math.cos(angle));
      case 'tan':
        if (_clean(math.cos(angle)) == 0) {
          throw const CalculationException('There is no such tangent');
        }
        return _clean(math.tan(angle));
      case 'asin' || 'acos' when value.abs() > 1:
        throw const CalculationException('Only for −1 to 1');
      case 'asin':
        return math.asin(value) * back;
      case 'acos':
        return math.acos(value) * back;
      case 'atan':
        return math.atan(value) * back;
      default:
        if (value <= 0) {
          throw const CalculationException('Only for numbers above 0');
        }
        return name == 'ln'
            ? math.log(value)
            : _clean(math.log(value) / math.ln10);
    }
  }

  /// Exactly 0 or a whole number where only a rounding error is left.
  static double _clean(double value) =>
      (value - value.roundToDouble()).abs() < 1e-14
      ? value.roundToDouble()
      : value;

  static double _factorial(double value) {
    if (value < 0 || value != value.roundToDouble()) {
      throw const CalculationException('Only for whole numbers from 0');
    }
    if (value > 170) throw const CalculationException("That's too large");
    var product = 1.0;
    for (var i = 2; i <= value; i++) {
      product *= i;
    }
    return product;
  }
}
