import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'color_wheel.dart';
import 'readable_color.dart';

/// Colors that tell things apart at a glance, as dots, bars and blocks.
const choiceColors = [
  0xFFD32F2F,
  0xFFC2185B,
  0xFF7B1FA2,
  0xFF512DA8,
  0xFF303F9F,
  0xFF1E5BD8,
  0xFF0288D1,
  0xFF0097A7,
  0xFF00796B,
  0xFF2E7D32,
  0xFF689F38,
  0xFFAFB42B,
  0xFFFBC02D,
  0xFFFFA000,
  0xFFF57C00,
  0xFFE64A19,
  0xFF5D4037,
  0xFF616161,
  0xFF546E7A,
  0xFF212121,
  0xFFF8CBDC,
  0xFFC8B0D4,
  0xFFB3E5FC,
  0xFFC8E6C9,
  0xFFFFF59D,
  0xFFFFCC80,
];

/// Opens a choice of colors, for something like a kind of planner entry
/// or a subject: common ones to tap, or any from a wheel. Returns the color
/// picked as 32-bit ARGB, or null if none was.
Future<int?> showColorChoice(
  BuildContext context, {
  required int initial,
  String title = 'Color',
}) => showDialog<int>(
  context: context,
  builder: (context) => _ColorChoiceDialog(initial: initial, title: title),
);

class _ColorChoiceDialog extends StatefulWidget {
  const _ColorChoiceDialog({required this.initial, required this.title});

  final int initial;
  final String title;

  @override
  State<_ColorChoiceDialog> createState() => _ColorChoiceDialogState();
}

class _ColorChoiceDialogState extends State<_ColorChoiceDialog> {
  late HSVColor _custom = HSVColor.fromColor(Color(widget.initial));
  late bool _showWheel = !choiceColors.contains(widget.initial);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final color in choiceColors)
                  ColorDot(
                    color: color,
                    selected: color == widget.initial,
                    onTap: () => Navigator.pop(context, color),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (!_showWheel)
              TextButton.icon(
                onPressed: () => setState(() => _showWheel = true),
                icon: const Icon(LucideIcons.palette),
                label: const Text('More colors'),
              )
            else ...[
              ColorWheel(
                color: _custom,
                diameter: 180,
                onChanged: (color) => setState(() => _custom = color),
              ),
              Slider(
                value: _custom.value,
                label: 'Brightness',
                onChanged: (value) =>
                    setState(() => _custom = _custom.withValue(value)),
              ),
              // The button goes on a line of its own where there's no room.
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      children: [
                        ColorDot(color: _custom.toColor().toARGB32()),
                        Text('This color', style: theme.textTheme.bodyMedium),
                      ],
                    ),
                    FilledButton(
                      onPressed: () =>
                          Navigator.pop(context, _custom.toColor().toARGB32()),
                      child: const Text('Use it'),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

/// The edge of a round sample of [color]: faint, or clear where the sample
/// would be lost against the app, such as black in the dark look.
Color sampleEdge(Color color, ColorScheme scheme) =>
    contrastOf(color, scheme.surface) < 1.5
    ? scheme.outline
    : scheme.outlineVariant;

/// A round sample of [color], ringed when [selected]; taps call [onTap].
class ColorDot extends StatelessWidget {
  const ColorDot({
    super.key,
    required this.color,
    this.selected = false,
    this.onTap,
    this.size = 36,
  });

  final int color;
  final bool selected;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dot = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Color(color),
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? scheme.onSurface : sampleEdge(Color(color), scheme),
          width: selected ? 3 : 1,
        ),
      ),
      child: selected
          ? Icon(LucideIcons.check, size: size / 2, color: textOn(Color(color)))
          : null,
    );
    if (onTap == null) return dot;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Color ${color.toRadixString(16).substring(2).toUpperCase()}',
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: dot,
      ),
    );
  }
}
