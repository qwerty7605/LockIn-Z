import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/color_palettes.dart';
import '../../../domain/models/text_look.dart';
import '../../core/even.dart';
import '../../core/readable_color.dart';
import '../../core/side_scroll.dart';
import 'styled_text_controller.dart';

/// Lets the user mix a color, starting from the one given.
typedef ColorAsker = Future<int?> Function(BuildContext context, int initial);

/// Buttons for how typed text looks: its lines' sizes, bold and the like,
/// colors, lists, sides and spacing. They change what's selected, or what's
/// typed next.
class TextStyleBar extends StatefulWidget {
  const TextStyleBar({
    super.key,
    required this.controller,
    required this.focus,
    required this.isOneRow,
    this.pickColor,
  });

  final StyledTextController controller;

  /// The box that's typed in, which keeps the keyboard.
  final FocusNode focus;

  /// Whether the buttons are in one row that scrolls, or in as many as they
  /// need.
  final bool isOneRow;
  final ColorAsker? pickColor;

  @override
  State<TextStyleBar> createState() => _TextStyleBarState();
}

class _TextStyleBarState extends State<TextStyleBar> {
  StyledTextController get controller => widget.controller;
  FocusNode get focus => widget.focus;
  ColorAsker? get pickColor => widget.pickColor;

  /// Whether the signs that keyboards lack show under the buttons.
  bool _showsSymbols = false;

  static const _symbols =
      '√ π ± × ÷ ≤ ≥ ≠ ≈ ∞ ° → ← ↑ ↓ ⇌ ⇒ '
      '½ ¼ ¾ ∑ ∫ ∂ ∆ ∠ ∈ ∪ ∩ ⊂ ∴ '
      'α β γ δ ε θ λ μ ρ σ τ φ ω Σ Φ Ω '
      '✓ ✗ ★ • – — “ ” ₱ € £ § ©';

  static const _sizes = {
    LineSize.normal: 'Normal text',
    LineSize.title: 'Title',
    LineSize.heading: 'Heading',
    LineSize.smallHeading: 'Small heading',
  };

  static const _sides = {
    TextSide.start: ('Left', LucideIcons.textAlignStart),
    TextSide.center: ('Center', LucideIcons.textAlignCenter),
    TextSide.end: ('Right', LucideIcons.textAlignEnd),
    TextSide.justified: ('Both edges', LucideIcons.textAlignJustify),
  };

  static final _spacings = {
    1.0: 'Single',
    1.15: '1.15',
    1.5: '1.5',
    2.0: 'Double',
  };

  /// Light ones, which words stay readable on.
  static const _highlights = [
    NamedColor('Yellow', 0xFFFFF176),
    NamedColor('Green', 0xFFC5E1A5),
    NamedColor('Blue', 0xFFB3E5FC),
    NamedColor('Pink', 0xFFF8BBD0),
    NamedColor('Orange', 0xFFFFCC80),
    NamedColor('Purple', 0xFFE1BEE7),
    NamedColor('Gray', 0xFFE0E0E0),
  ];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final buttons = _buttons(context);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.isOneRow)
            SideScroll(children: buttons)
          else
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: buttons,
            ),
          if (_showsSymbols)
            SideScroll(
              children: [
                for (final symbol in _symbols.split(' '))
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size.square(44),
                      padding: EdgeInsets.zero,
                      foregroundColor: Theme.of(context).colorScheme.onSurface,
                      textStyle: Theme.of(context).textTheme.titleMedium,
                    ),
                    onPressed: () {
                      controller.type(symbol);
                      focus.requestFocus();
                    },
                    child: Text(symbol),
                  ),
              ],
            ),
        ],
      );
    },
  );

  List<Widget> _buttons(BuildContext context) {
    final letters = controller.letters;
    final line = controller.line;
    final look = controller.look;
    Widget mark(LetterMark mark, String name, IconData icon) => _button(
      context,
      name,
      icon,
      () => controller.toggle(mark),
      isOn: letters.has(mark),
    );
    Widget marker(LineMarker marker, String name, IconData icon) => _button(
      context,
      name,
      icon,
      () => controller.toggleMarker(marker),
      isOn: line.marker == marker,
    );
    final isList = line.marker != LineMarker.none;
    return [
      _menu<LineSize>(
        context,
        tooltip: 'Title or heading',
        icon: LucideIcons.heading,
        current: line.size,
        items: {
          for (final size in LineSize.values) size: (_sizes[size]!, null),
        },
        onPicked: (size) =>
            controller.changeLines((line) => line.copyWith(size: size)),
        isOn: line.size != LineSize.normal,
      ),
      mark(LetterMark.bold, 'Bold', LucideIcons.bold),
      mark(LetterMark.italic, 'Italic', LucideIcons.italic),
      mark(LetterMark.underline, 'Underline', LucideIcons.underline),
      marker(LineMarker.bullet, 'Bullets', LucideIcons.list),
      marker(LineMarker.number, 'Numbers', LucideIcons.listOrdered),
      marker(LineMarker.letter, 'Letters', LucideIcons.arrowDownAZ),
      marker(LineMarker.checkbox, 'Checkboxes', LucideIcons.listChecks),
      mark(LetterMark.strike, 'Strikethrough', LucideIcons.strikethrough),
      _button(
        context,
        'Color of the words',
        LucideIcons.baseline,
        () => _pick(
          context,
          title: 'Color of the words',
          none: "The text's own color",
          colors: colorPalettes.first.colors,
          current: letters.color,
          onPicked: (color) =>
              controller.changeLetters((look) => look.withColor(color)),
        ),
        isOn: letters.color != null,
      ),
      _button(
        context,
        'Highlight the words',
        LucideIcons.highlighter,
        () => _pick(
          context,
          title: 'Highlight the words',
          none: 'No highlight',
          colors: _highlights,
          current: letters.highlight,
          onPicked: (color) =>
              controller.changeLetters((look) => look.withHighlight(color)),
        ),
        isOn: letters.highlight != null,
      ),
      _button(
        context,
        'Out of the list',
        LucideIcons.listIndentDecrease,
        isList && line.level > 0
            ? () => controller.changeLines(
                (line) => line.copyWith(level: line.level - 1),
              )
            : null,
      ),
      _button(
        context,
        'Into a smaller list',
        LucideIcons.listIndentIncrease,
        isList && line.level < LineLook.deepest
            ? () => controller.changeLines(
                (line) => line.copyWith(level: line.level + 1),
              )
            : null,
      ),
      _menu<TextSide>(
        context,
        tooltip: 'Side of the lines',
        icon: _sides[look.side]!.$2,
        current: look.side,
        items: _sides,
        onPicked: (side) =>
            controller.look = controller.look.copyWith(side: side),
        isOn: look.side != TextSide.start,
      ),
      _menu<double>(
        context,
        tooltip: 'Space between lines',
        icon: LucideIcons.listChevronsUpDown,
        current: look.spacing,
        items: {
          for (final MapEntry(:key, :value) in _spacings.entries)
            key: (value, null),
        },
        onPicked: (spacing) =>
            controller.look = controller.look.copyWith(spacing: spacing),
        isOn: look.spacing != 1,
      ),
      mark(LetterMark.raised, 'Raised, as in x²', LucideIcons.superscript),
      mark(LetterMark.lowered, 'Lowered, as in H₂O', LucideIcons.subscript),
      _button(
        context,
        'Symbols',
        LucideIcons.omega,
        () => setState(() => _showsSymbols = !_showsSymbols),
        isOn: _showsSymbols,
      ),
      _button(
        context,
        'Color of the box',
        LucideIcons.paintBucket,
        () => _pick(
          context,
          title: 'Color of the box',
          none: 'No color',
          colors: _highlights,
          current: look.fill,
          onPicked: (color) =>
              controller.look = controller.look.copyWith(fill: () => color),
        ),
        isOn: look.fill != null,
      ),
      _button(
        context,
        'Line around the box',
        LucideIcons.square,
        () => _pick(
          context,
          title: 'Line around the box',
          none: 'No line',
          colors: colorPalettes.first.colors,
          current: look.border,
          onPicked: (color) =>
              controller.look = controller.look.copyWith(border: () => color),
        ),
        isOn: look.border != null,
      ),
      _button(
        context,
        'Plain letters',
        LucideIcons.removeFormatting,
        letters == LetterLook.plain
            ? null
            : () => controller.changeLetters((_) => LetterLook.plain),
      ),
    ];
  }

  Widget _button(
    BuildContext context,
    String name,
    IconData icon,
    VoidCallback? onPressed, {
    bool isOn = false,
  }) => IconButton(
    tooltip: name,
    isSelected: isOn,
    icon: Icon(icon),
    onPressed: onPressed == null
        ? null
        : () {
            onPressed();
            focus.requestFocus();
          },
    style: _style(context, isOn: isOn),
  );

  /// What's on stands out from the rest.
  static ButtonStyle _style(BuildContext context, {required bool isOn}) {
    final colors = Theme.of(context).colorScheme;
    // Narrower than usual, so a phone shows that there are more of them.
    final small = IconButton.styleFrom(
      minimumSize: const Size(42, 44),
      padding: EdgeInsets.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
    return isOn
        ? IconButton.styleFrom(
            backgroundColor: colors.secondaryContainer,
            foregroundColor: colors.onSecondaryContainer,
          ).merge(small)
        : small;
  }

  Widget _menu<T>(
    BuildContext context, {
    required String tooltip,
    required IconData icon,
    required T current,
    required Map<T, (String, IconData?)> items,
    required ValueChanged<T> onPicked,
    required bool isOn,
  }) => PopupMenuButton<T>(
    tooltip: tooltip,
    icon: Icon(icon),
    initialValue: current,
    style: _style(context, isOn: isOn),
    onSelected: (value) {
      onPicked(value);
      focus.requestFocus();
    },
    onCanceled: focus.requestFocus,
    itemBuilder: (context) => [
      for (final MapEntry(key: value, value: (name, icon)) in items.entries)
        CheckedPopupMenuItem(
          value: value,
          checked: value == current,
          child: icon == null
              ? Text(name)
              : Row(
                  children: [
                    Icon(icon, size: 20),
                    const SizedBox(width: 12),
                    Flexible(child: Text(name)),
                  ],
                ),
        ),
    ],
  );

  Future<void> _pick(
    BuildContext context, {
    required String title,
    required String none,
    required List<NamedColor> colors,
    required int? current,
    required ValueChanged<int?> onPicked,
  }) async {
    final picked = await showDialog<({int? color, bool mix})>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: EvenWrap(
            spacing: 0,
            runSpacing: 0,
            children: [
              for (final NamedColor(:name, :value) in colors)
                IconButton(
                  tooltip: name,
                  isSelected: value == current,
                  icon: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Color(value),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                    child: SizedBox.square(
                      dimension: 32,
                      child: value == current
                          ? Icon(
                              LucideIcons.check,
                              size: 20,
                              color: textOn(Color(value)),
                            )
                          : null,
                    ),
                  ),
                  onPressed: () =>
                      Navigator.pop(context, (color: value, mix: false)),
                ),
            ],
          ),
        ),
        actionsOverflowButtonSpacing: 4,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, (color: null, mix: false)),
            child: Text(none),
          ),
          if (pickColor != null)
            TextButton(
              onPressed: () => Navigator.pop(context, (color: null, mix: true)),
              child: const Text('More colors'),
            ),
        ],
      ),
    );
    if (picked == null || !context.mounted) return;
    if (!picked.mix) {
      onPicked(picked.color);
    } else if (await pickColor!(context, current ?? colors.first.value)
        case final mixed?) {
      onPicked(mixed);
    }
    focus.requestFocus();
  }
}
