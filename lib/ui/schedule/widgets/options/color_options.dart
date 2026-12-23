import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/class_schedule.dart';
import '../../../../domain/models/schedule_designs.dart';
import '../../../core/color_choice.dart';
import '../../../core/readable_color.dart';
import '../../drawing/schedule_options.dart';
import '../../view_models/schedule_view_model.dart';
import 'option_widgets.dart';

/// The app's sets of colors: each design's, once.
final List<({String name, ScheduleColors colors})> _sets = () {
  final seen = <ScheduleColors>{};
  return [
    for (final each in scheduleTemplates)
      if (seen.add(each.design.colors))
        (name: each.name, colors: each.design.colors),
  ];
}();

/// A design's colors: a set to pick, or each to change on its own.
class ColorOptions extends StatelessWidget {
  const ColorOptions({super.key, required this.schedule});

  final ClassSchedule schedule;

  static const _setWidth = 76.0;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ScheduleViewModel>();
    final design = schedule.look.design;
    final colors = design.colors;
    final hasPhoto = viewModel.photo != null;
    void set(ScheduleColors colors) =>
        viewModel.setDesign(design.copyWith(colors: colors));
    // Without a second color, cards on a sheet are a shade of the sheet's.
    final onSheet = design.panel != SchedulePanel.none;
    final each = [
      if (design.usesPaper(hasPhoto: hasPhoto))
        (
          design.backdrop == ScheduleBackdrop.photo && hasPhoto
              ? 'Fades to'
              : 'Background',
          colors.paper,
          (int color) => colors.copyWith(paper: color),
        ),
      if (design.usesPaper2(hasPhoto: hasPhoto))
        (
          switch (design.backdrop) {
            ScheduleBackdrop.blend ||
            ScheduleBackdrop.glow ||
            ScheduleBackdrop.photo => 'Blends into',
            _ => 'Pattern',
          },
          colors.paper2,
          (int color) => colors.copyWith(paper2: color),
        ),
      ('Words', colors.ink, (int color) => colors.copyWith(ink: color)),
      if (design.usesAccent)
        (
          'Accent',
          colors.accent,
          (int color) => colors.copyWith(accent: color),
        ),
      if (design.usesCard)
        (
          design.panel == SchedulePanel.paper ||
                  design.panel == SchedulePanel.receipt
              ? 'Sheet'
              : 'Cards',
          colors.card,
          (int color) => colors.copyWith(card: color),
        ),
      if (design.usesCard2)
        (
          onSheet ? 'Cards' : 'Other cards',
          colors.card2,
          (int color) => colors.copyWith(card2: color),
        ),
    ];
    return OptionList(
      children: [
        OptionGroup(
          title: 'Ready-made colors',
          children: [
            OptionTiles(
              inOneRow: true,
              picked: _sets.indexWhere((each) => each.colors == colors),
              tileWidth: _setWidth,
              children: [
                for (final (:name, colors: set) in _sets)
                  OptionTile(
                    label: name,
                    semanticsLabel: 'Colors of $name',
                    selected: set == colors,
                    width: _setWidth,
                    onTap: () =>
                        viewModel.setDesign(design.copyWith(colors: set)),
                    child: _SetSample(colors: set),
                  ),
              ],
            ),
          ],
        ),
        OptionGroup(
          title: 'Each color',
          children: [
            Wrap(
              spacing: 4,
              runSpacing: 8,
              children: [
                for (final (label, color, change) in each)
                  _ColorButton(
                    label: label,
                    color: color,
                    onChanged: (color) => set(change(color)),
                  ),
              ],
            ),
          ],
        ),
        if (design.usesClassColors || design.usesColorDays)
          OptionGroup(
            title: 'Classes',
            children: [
              if (design.usesClassColors) ...[
                OptionChips(
                  values: ScheduleClassColors.values,
                  selected: design.classColors,
                  labelOf: (value) => value.label,
                  onSelected: (value) =>
                      viewModel.setDesign(design.withClassColors(value)),
                ),
                if (design.classColors == ScheduleClassColors.own)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      "Change a class's own color by tapping the class in "
                      'the list of classes.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
              ],
              if (design.usesColorDays)
                OptionSwitch(
                  title: 'A color for each day',
                  value: design.colorDays,
                  onChanged: (value) =>
                      viewModel.setDesign(design.withColorDays(value)),
                ),
              if (design.usesSetOnDays || design.usesSetOnClasses)
                _SetEditor(
                  design: design,
                  title: design.usesSetOnDays
                      ? 'Days get these in turn:'
                      : 'Classes get these in turn:',
                ),
            ],
          ),
        // Around the classes, where they don't have them.
        if (design.usesSet && !design.usesSetOnDays && !design.usesSetOnClasses)
          OptionGroup(
            title: 'Drawings',
            children: [
              _SetEditor(
                design: design,
                title: 'Drawings and patterns get these in turn:',
              ),
            ],
          ),
      ],
    );
  }
}

/// What a set of colors looks like, in small.
class _SetSample extends StatelessWidget {
  const _SetSample({required this.colors});

  final ScheduleColors colors;

  @override
  Widget build(BuildContext context) {
    final paper = Color(colors.paper);
    return Container(
      width: 76,
      height: 60,
      color: paper,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Aa',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontSize: 19,
              height: 1.2,
              fontWeight: FontWeight.w700,
              color: legible(Color(colors.ink), [paper]),
            ),
          ),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final color in [
                colors.accent,
                ...(colors.classes.isEmpty ? [colors.card] : colors.classes)
                    .take(3),
              ])
                Container(
                  width: 11,
                  height: 11,
                  margin: const EdgeInsets.symmetric(horizontal: 1.5),
                  decoration: BoxDecoration(
                    color: Color(color),
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A color under its name, to tap and change. Null for none yet.
class _ColorButton extends StatelessWidget {
  const _ColorButton({
    required this.label,
    required this.color,
    required this.onChanged,
  });

  final String label;
  final int? color;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Future<void> pick() async {
      final picked = await showColorChoice(
        context,
        initial: color ?? 0xFFFFFFFF,
        title: label,
      );
      if (picked != null) onChanged(picked);
    }

    return Semantics(
      button: true,
      label: '$label color',
      excludeSemantics: true,
      onTap: pick,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: pick,
        child: SizedBox(
          // Wide enough for "Background", also in big letters.
          width: math.max(82, MediaQuery.textScalerOf(context).scale(70)),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                if (color case final color?)
                  ColorDot(color: color, size: 40)
                else
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: theme.colorScheme.outline),
                    ),
                    child: const Icon(LucideIcons.plus, size: 18),
                  ),
                const SizedBox(height: 4),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The set of colors classes or days get in turn: tap one to change it.
class _SetEditor extends StatelessWidget {
  const _SetEditor({required this.design, required this.title});

  final ScheduleDesign design;

  /// What gets the colors.
  final String title;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.read<ScheduleViewModel>();
    final colors = design.colors;
    // Without any, the accent is all there is.
    final classes = colors.classes.isEmpty ? [colors.accent] : colors.classes;
    void set(List<int> classes) => viewModel.setDesign(
      design.copyWith(colors: colors.copyWith(classes: classes)),
    );
    Future<void> pick(int index) async {
      final isNew = index == classes.length;
      final picked = await showColorChoice(
        context,
        initial: isNew ? classes.last : classes[index],
        title: isNew ? 'New color' : 'Color ${index + 1}',
      );
      if (picked == null) return;
      set([
        for (final (i, color) in classes.indexed) i == index ? picked : color,
        if (isNew) picked,
      ]);
    }

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (index, color) in classes.indexed)
                ColorDot(color: color, onTap: () => pick(index)),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 4,
            children: [
              if (classes.length < ScheduleColors.maxClasses)
                TextButton.icon(
                  icon: const Icon(LucideIcons.plus),
                  label: const Text('Add'),
                  onPressed: () => pick(classes.length),
                ),
              if (classes.length > 1) ...[
                TextButton.icon(
                  icon: const Icon(LucideIcons.minus),
                  label: const Text('Remove last'),
                  onPressed: () => set(classes.sublist(0, classes.length - 1)),
                ),
                TextButton.icon(
                  icon: const Icon(LucideIcons.shuffle),
                  label: const Text('Swap around'),
                  onPressed: () => set([...classes.skip(1), classes.first]),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
