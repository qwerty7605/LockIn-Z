import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/calculation.dart';
import '../../core/layout/window_size.dart';
import '../../core/sheet.dart';

/// Opens the calculator. With [onInsert], what was worked out can be put on
/// the page.
Future<void> showCalculator(
  BuildContext context, {
  ValueChanged<String>? onInsert,
}) => showSheet<void>(
  context,
  constraints: const BoxConstraints(maxWidth: 480),
  builder: (context) => _Calculator(onInsert: onInsert),
);

typedef _Worked = ({String sum, String result});

/// What was worked out last, newest first, until the app closes.
final _history = <_Worked>[];
const _mostHistory = 20;

/// What was typed when it was last closed, and how angles are read, so
/// looking at the notes in between loses nothing.
var _lastSum = '';
var _lastDegrees = true;

class _Calculator extends StatefulWidget {
  const _Calculator({required this.onInsert});

  final ValueChanged<String>? onInsert;

  @override
  State<_Calculator> createState() => _CalculatorState();
}

class _CalculatorState extends State<_Calculator> {
  String _sum = _lastSum;
  bool _degrees = _lastDegrees;
  bool _more = false;

  /// Whether what's shown is a result, so a digit starts anew.
  bool _isResult = false;
  String? _error;

  /// The last sum with its result, which can be put on the page.
  _Worked? _worked;

  void _set(String sum) => setState(() {
    if (sum.length > mostSumLetters) return;
    _sum = _lastSum = sum;
    _isResult = false;
    _error = null;
    _worked = null;
  });

  void _type(String symbol) {
    final startsAnew = _isResult && RegExp(r'^[0-9.√πe(a-z]').hasMatch(symbol);
    _set(startsAnew ? symbol : '$_sum$symbol');
  }

  void _back() =>
      _set(_sum.replaceFirst(RegExp(r'((a?(sin|cos|tan)|log|ln)\(|.)$'), ''));

  /// What it comes to so far; null while it isn't finished, or is only a
  /// number.
  String? get _preview {
    if (_isResult || !RegExp(r'[^0-9.,]').hasMatch(_sum)) return null;
    try {
      return formatResult(calculate(_sum, degrees: _degrees));
    } on CalculationException {
      return null;
    }
  }

  void _equals() {
    if (_sum.isEmpty || _isResult) return;
    try {
      final result = formatResult(calculate(_sum, degrees: _degrees));
      setState(() {
        final worked = _worked = (sum: _sum, result: result);
        _history.insert(0, worked);
        if (_history.length > _mostHistory) _history.removeLast();
        _sum = _lastSum = result;
        _isResult = true;
        _error = null;
      });
    } on CalculationException catch (error) {
      setState(() => _error = error.message);
    }
  }

  void _copy() {
    Clipboard.setData(ClipboardData(text: _preview ?? _sum));
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Copied')));
  }

  void _insert() {
    final worked = _worked;
    final preview = _preview;
    final text = worked != null
        ? '${worked.sum} = ${worked.result}'
        : preview == null
        ? _sum
        : '$_sum = $preview';
    Navigator.pop(context);
    widget.onInsert!(text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preview = _preview;
    return SingleChildScrollView(
      padding: EdgeInsets.only(bottom: 16 + coveredBottom(context)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: sheetRowWithButton,
            child: Row(
              children: [
                Expanded(
                  child: Text('Calculator', style: theme.textTheme.titleLarge),
                ),
                if (_history.isNotEmpty)
                  PopupMenuButton<_Worked>(
                    tooltip: 'What you worked out before',
                    icon: const Icon(LucideIcons.history),
                    onSelected: (worked) {
                      final continues = RegExp(r'[+−×÷^(√]$').hasMatch(_sum);
                      _set(continues ? '$_sum${worked.result}' : worked.result);
                    },
                    itemBuilder: (context) => [
                      for (final worked in _history)
                        PopupMenuItem(
                          value: worked,
                          child: Text(
                            '${worked.sum} = ${worked.result}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ),
                IconButton(
                  tooltip: 'Copy the result',
                  icon: const Icon(LucideIcons.copy),
                  onPressed: _sum.isEmpty ? null : _copy,
                ),
                if (widget.onInsert != null)
                  IconButton(
                    tooltip: 'Put it on the page',
                    icon: const Icon(LucideIcons.filePlusCorner),
                    onPressed: _sum.isEmpty ? null : _insert,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: sheetMargin),
            // The end is what's being typed.
            reverse: true,
            child: Text(
              _sum.isEmpty ? '0' : _sum,
              maxLines: 1,
              style: theme.textTheme.headlineMedium,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: sheetMargin),
            child: Text(
              _error ?? (preview == null ? '' : '= $preview'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (_more) ...[
            _row([
              _key('sin', () => _type('sin(')),
              _key('cos', () => _type('cos(')),
              _key('tan', () => _type('tan(')),
              _key(
                _degrees ? 'Deg' : 'Rad',
                () => setState(() => _degrees = _lastDegrees = !_degrees),
                says: _degrees
                    ? 'Angles in degrees. Change to radians'
                    : 'Angles in radians. Change to degrees',
              ),
            ]),
            _row([
              _key('sin⁻¹', () => _type('asin(')),
              _key('cos⁻¹', () => _type('acos(')),
              _key('tan⁻¹', () => _type('atan(')),
              _key('n!', () => _type('!')),
            ]),
            _row([
              _key('log', () => _type('log(')),
              _key('ln', () => _type('ln(')),
              _key('π', () => _type('π')),
              _key('e', () => _type('e')),
            ]),
          ],
          _row([
            _key(
              _more ? 'Less' : 'More',
              () => setState(() => _more = !_more),
              says: _more ? 'Fewer buttons' : 'More buttons',
            ),
            _key('√', () => _type('√')),
            _key('x²', () => _type('²')),
            _key('xʸ', () => _type('^')),
          ]),
          _row([
            _key('C', () => _set(''), says: 'Clear'),
            _key('( )', _bracket, says: 'Bracket'),
            _key('%', () => _type('%')),
            _key('÷', () => _type('÷'), strong: true),
          ]),
          for (final (digits, symbol) in const [
            ('789', '×'),
            ('456', '−'),
            ('123', '+'),
          ])
            _row([
              for (final digit in digits.split(''))
                _key(digit, () => _type(digit), number: true),
              _key(symbol, () => _type(symbol), strong: true),
            ]),
          _row([
            _key('0', () => _type('0'), number: true),
            _key('.', () => _type('.'), number: true),
            _key('⌫', _back, says: 'Delete the last one', number: true),
            _key('=', _equals, says: 'Equals', filled: true),
          ]),
        ],
      ),
    );
  }

  /// Opens a bracket, or closes the open one when there's something in it.
  void _bracket() {
    final open = '('.allMatches(_sum).length - ')'.allMatches(_sum).length;
    final closes = open > 0 && RegExp(r'[0-9.)πe%!²]$').hasMatch(_sum);
    _type(closes ? ')' : '(');
  }

  Widget _row(List<Widget> keys) => Padding(
    // Each key has 3 of its own around it.
    padding: const EdgeInsets.symmetric(horizontal: sheetMargin - 3),
    child: Row(
      children: [
        for (final key in keys)
          Expanded(
            child: Padding(padding: const EdgeInsets.all(3), child: key),
          ),
      ],
    ),
  );

  Widget _key(
    String label,
    VoidCallback onPressed, {
    String? says,
    bool number = false,
    bool strong = false,
    bool filled = false,
  }) {
    final colors = Theme.of(context).colorScheme;
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: filled
            ? colors.primary
            : strong
            ? colors.secondaryContainer
            : number
            ? colors.surfaceContainerHighest
            : colors.surfaceContainerLow,
        foregroundColor: filled ? colors.onPrimary : colors.onSurface,
        padding: EdgeInsets.zero,
        minimumSize: const Size(0, 48),
      ),
      onPressed: onPressed,
      child: Semantics(
        label: says,
        excludeSemantics: says != null,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label, style: const TextStyle(fontSize: 20)),
        ),
      ),
    );
  }
}
