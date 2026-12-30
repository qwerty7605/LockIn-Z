import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/window_place.dart';
import '../../core/floating_window.dart';
import '../view_models/calculator_view_model.dart';

/// [child], the whole app, with the calculator floating over it while it's
/// open. Its [CalculatorViewModel] is provided above it.
class CalculatorLayer extends StatelessWidget {
  const CalculatorLayer({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final calculator = context.read<CalculatorViewModel>();
    final isOpen = context.select<CalculatorViewModel, bool>(
      (calculator) => calculator.isOpen,
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        Listener(
          onPointerDown: (_) => calculator.touched(here: false),
          child: child,
        ),
        if (isOpen)
          // Between the phone's own bars, and above its keyboard.
          Padding(
            padding:
                MediaQuery.paddingOf(context) +
                MediaQuery.viewInsetsOf(context),
            // What's being written keeps the keys of a real keyboard. The
            // names of its buttons need an overlay, and the app's is under it.
            child: ExcludeFocus(
              child: Overlay.wrap(child: const _CalculatorWindow()),
            ),
          ),
      ],
    );
  }
}

class _CalculatorWindow extends StatelessWidget {
  const _CalculatorWindow();

  /// The rows of buttons, and how many more there are with the sines and
  /// logarithms.
  static const _rows = 6;
  static const _moreRows = 3;

  /// How much of the window isn't buttons.
  static const _rest = FloatingWindow.frame + _screenHeight;
  static const _screenHeight = 72.0;

  static const _narrowest = 240.0;

  /// The window is placed as it is without those rows, and is taller by them
  /// while they're there, so the buttons stay as big as the user made them.
  static WindowPlace _withRows(WindowPlace place, int rows, int asWith) =>
      place.copyWith(
        height: _rest + math.max(0, place.height - _rest) * rows / asWith,
      );

  @override
  Widget build(BuildContext context) {
    final calculator = context.watch<CalculatorViewModel>();
    final rows = _rows + (calculator.hasMore ? _moreRows : 0);
    return Listener(
      behavior: HitTestBehavior.deferToChild,
      onPointerDown: (_) => calculator.touched(here: true),
      child: FloatingWindow(
        name: 'calculator',
        place: _withRows(calculator.place, rows, _rows),
        onPlaced: (place) => calculator.setPlace(_withRows(place, _rows, rows)),
        smallest: Size(_narrowest, _rest + rows * _Keys.shortest),
        start: [
          _BarButton(
            tooltip: 'What you worked out before',
            icon: LucideIcons.history,
            isSelected: calculator.showsHistory,
            onPressed: calculator.history.isEmpty
                ? null
                : () => calculator.showHistory(!calculator.showsHistory),
          ),
          _BarButton(
            tooltip: 'Copy the result',
            icon: LucideIcons.copy,
            onPressed: calculator.sum.isEmpty
                ? null
                : () => _copy(context, calculator.result),
          ),
        ],
        end: [
          if (calculator.canInsert)
            _BarButton(
              tooltip: 'Put it on the page',
              icon: LucideIcons.filePlusCorner,
              onPressed: calculator.sum.isEmpty ? null : calculator.insert,
            ),
          _BarButton(
            tooltip: 'Close the calculator',
            icon: LucideIcons.x,
            onPressed: calculator.close,
          ),
        ],
        // The buttons are as big as the user makes the window.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: _screenHeight, child: _Screen(calculator)),
              Expanded(
                child: calculator.showsHistory
                    ? _History(calculator)
                    : _Keys(calculator),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static void _copy(BuildContext context, String result) {
    Clipboard.setData(ClipboardData(text: result));
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Copied')));
  }
}

/// A button on the window's bar.
class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.isSelected,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool? isSelected;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    isSelected: isSelected,
    iconSize: 20,
    constraints: const BoxConstraints.tightFor(width: 44, height: 44),
    padding: EdgeInsets.zero,
    style: IconButton.styleFrom(
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    icon: Icon(icon),
    onPressed: onPressed,
  );
}

/// What's typed, and what it comes to so far.
class _Screen extends StatelessWidget {
  const _Screen(this.calculator);

  final CalculatorViewModel calculator;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preview = calculator.preview;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          // The end is what's being typed.
          reverse: true,
          child: Text(
            calculator.sum.isEmpty ? '0' : calculator.sum,
            maxLines: 1,
            style: theme.textTheme.headlineSmall,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            calculator.error ?? (preview == null ? '' : '= $preview'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

/// What was worked out before, where the buttons were. Tapping one goes on
/// with its result.
class _History extends StatelessWidget {
  const _History(this.calculator);

  final CalculatorViewModel calculator;

  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.zero,
    children: [
      for (final worked in calculator.history)
        ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          title: Text(
            '${worked.sum} = ${worked.result}',
            textAlign: TextAlign.end,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          onTap: () => calculator.use(worked),
        ),
    ],
  );
}

/// The buttons, as tall as the window has room for. In a very low one, such
/// as on a phone held sideways, they scroll.
class _Keys extends StatelessWidget {
  const _Keys(this.calculator);

  final CalculatorViewModel calculator;

  /// The lowest a row gets.
  static const shortest = 38.0;

  /// The room around the buttons, and between them.
  static const _gap = 4.0;

  @override
  Widget build(BuildContext context) {
    final type = calculator.type;
    final degrees = calculator.degrees;
    final more = calculator.hasMore;
    final rows = [
      if (more) ...[
        [
          _Key('sin', () => type('sin(')),
          _Key('cos', () => type('cos(')),
          _Key('tan', () => type('tan(')),
          _Key(
            degrees ? 'Deg' : 'Rad',
            () => calculator.setDegrees(!degrees),
            says: degrees
                ? 'Angles in degrees. Change to radians'
                : 'Angles in radians. Change to degrees',
          ),
        ],
        [
          _Key('sin⁻¹', () => type('asin(')),
          _Key('cos⁻¹', () => type('acos(')),
          _Key('tan⁻¹', () => type('atan(')),
          _Key('n!', () => type('!')),
        ],
        [
          _Key('log', () => type('log(')),
          _Key('ln', () => type('ln(')),
          _Key('π', () => type('π')),
          _Key('e', () => type('e')),
        ],
      ],
      [
        _Key(
          more ? 'Less' : 'More',
          () => calculator.setMore(!more),
          says: more ? 'Fewer buttons' : 'More buttons',
        ),
        _Key('√', () => type('√')),
        _Key('x²', () => type('²')),
        _Key('xʸ', () => type('^')),
      ],
      [
        _Key('C', calculator.clear, says: 'Clear'),
        _Key('( )', calculator.bracket, says: 'Bracket'),
        _Key('%', () => type('%')),
        _Key('÷', () => type('÷'), look: _KeyLook.sign),
      ],
      for (final (digits, sign) in const [
        ('789', '×'),
        ('456', '−'),
        ('123', '+'),
      ])
        [
          for (final digit in digits.split(''))
            _Key(digit, () => type(digit), look: _KeyLook.number),
          _Key(sign, () => type(sign), look: _KeyLook.sign),
        ],
      [
        _Key('0', () => type('0'), look: _KeyLook.number),
        _Key('.', () => type('.'), look: _KeyLook.number),
        _Key(
          '⌫',
          calculator.deleteLast,
          says: 'Delete the last one',
          look: _KeyLook.number,
        ),
        _Key('=', calculator.equals, says: 'Equals', look: _KeyLook.equals),
      ],
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = math.max(shortest, constraints.maxHeight / rows.length);
        return SingleChildScrollView(
          // The numbers are at the end.
          reverse: true,
          padding: const EdgeInsets.symmetric(horizontal: 12 - _gap / 2),
          child: Column(
            children: [
              for (final row in rows)
                SizedBox(
                  height: height,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final key in row)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(_gap / 2),
                            child: key,
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

enum _KeyLook { plain, number, sign, equals }

class _Key extends StatelessWidget {
  const _Key(
    this.label,
    this.onPressed, {
    this.says,
    this.look = _KeyLook.plain,
  });

  final String label;
  final VoidCallback onPressed;

  /// What it's called, if that isn't [label].
  final String? says;
  final _KeyLook look;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: switch (look) {
          _KeyLook.plain => colors.surfaceContainerLow,
          _KeyLook.number => colors.surfaceContainerHighest,
          _KeyLook.sign => colors.secondaryContainer,
          _KeyLook.equals => colors.primary,
        },
        foregroundColor: look == _KeyLook.equals
            ? colors.onPrimary
            : colors.onSurface,
        padding: EdgeInsets.zero,
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
