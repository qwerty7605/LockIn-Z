import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/readable_color.dart';
import '../../../core/side_scroll.dart';

/// A section of options, scrolling where there's no room for all of them.
class OptionList extends StatelessWidget {
  const OptionList({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
    children: children,
  );
}

/// [children] under their [title].
class OptionGroup extends StatelessWidget {
  const OptionGroup({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: Theme.of(context).textTheme.titleSmall),
        ),
        const SizedBox(height: 8),
        ...children,
      ],
    ),
  );
}

/// One of [values] to pick.
class OptionChips<T> extends StatelessWidget {
  const OptionChips({
    super.key,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final value in values)
        ChoiceChip(
          label: Text(labelOf(value)),
          selected: value == selected,
          onSelected: (_) => onSelected(value),
        ),
    ],
  );
}

/// A number to change with a slider: [onChanged] while it moves, and [onEnd]
/// when it's let go.
class OptionSlider extends StatelessWidget {
  const OptionSlider({
    super.key,
    required this.label,
    required this.value,
    this.min = 0,
    this.max = 1,
    required this.onChanged,
    required this.onEnd,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(width: 104, child: Text(label)),
      Expanded(
        child: MergeSemantics(
          child: Semantics(
            label: label,
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              onChanged: onChanged,
              onChangeEnd: (_) => onEnd(),
            ),
          ),
        ),
      ),
    ],
  );
}

/// Something to turn on or off.
class OptionSwitch extends StatelessWidget {
  const OptionSwitch({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    subtitle: switch (subtitle) {
      final subtitle? => Text(subtitle),
      null => null,
    },
    value: value,
    onChanged: onChanged,
  );
}

/// How far to scroll a row [length] long at first, so that what's from
/// [from] to [to] in it is in the middle of the [room] there is.
double startAt({
  required double from,
  required double to,
  required double length,
  required double room,
}) => ((from + to - room) / 2).clamp(0, math.max(0, length - room));

/// Tiles [tileWidth] wide to pick one of. Where they'd take many rows, two
/// that scroll sideways, so that the options under them stay in sight, or
/// always one if they're [inOneRow]. They start at the one at [picked].
class OptionTiles extends StatelessWidget {
  const OptionTiles({
    super.key,
    this.inOneRow = false,
    required this.picked,
    required this.tileWidth,
    required this.children,
  });

  final bool inOneRow;

  /// Below 0 if it's none of them.
  final int picked;
  final double tileWidth;
  final List<Widget> children;

  static const _apart = 10.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final step = tileWidth + _apart;
      final inRow = (width + _apart) ~/ step;
      if (!inOneRow && children.length <= inRow * (width < 480 ? 2 : 3)) {
        return Wrap(spacing: _apart, runSpacing: _apart, children: children);
      }
      final rows = inOneRow ? 1 : 2;
      final at = math.max(0, picked) ~/ rows * step;
      return SideScroll(
        start: startAt(
          from: at,
          to: at + tileWidth,
          length: (children.length / rows).ceil() * step - _apart,
          room: width,
        ),
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: _apart,
            children: [
              for (var row = 0; row < rows; row++)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: _apart,
                  children: [
                    for (var i = row; i < children.length; i += rows)
                      children[i],
                  ],
                ),
            ],
          ),
        ],
      );
    },
  );
}

/// A picture of a choice over its [label], ringed when [selected].
class OptionTile extends StatelessWidget {
  const OptionTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.onLongPress,
    this.radius = 12,
    required this.width,
    this.labelLines = 1,
    this.semanticsLabel,
    required this.child,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final double radius;
  final double width;
  final int labelLines;

  /// What screen readers say for [label], if that's not enough on its own.
  final String? semanticsLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: semanticsLabel ?? label,
      excludeSemantics: true,
      onTap: onTap,
      onLongPress: onLongPress,
      child: SizedBox(
        width: width,
        child: InkWell(
          borderRadius: BorderRadius.circular(radius),
          onTap: onTap,
          onLongPress: onLongPress,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(radius),
                    child: child,
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(radius),
                          border: Border.all(
                            color: selected
                                ? scheme.primary
                                : scheme.outlineVariant,
                            width: selected ? 3 : 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (selected)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          LucideIcons.check,
                          size: 12,
                          color: textOn(scheme.primary),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: labelLines,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: selected ? FontWeight.w600 : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
