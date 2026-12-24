import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/app_look.dart';
import '../../core/color_choice.dart';
import '../../core/layout/window_size.dart';
import '../../core/readable_color.dart';
import '../../core/screen_title.dart';
import '../../core/themes/app_theme.dart';
import '../view_models/look_view_model.dart';

/// The main colors offered, besides the app's own lilac and blush and one
/// of the user's own.
const lookColors = {
  0xFF2F6FD6: 'Blue',
  0xFF0E8577: 'Teal',
  0xFF3B8A4A: 'Green',
  0xFFD2457A: 'Pink',
  0xFFE0712A: 'Orange',
};

/// What each word size is called.
extension WordSizeLabels on double {
  String wordSizeLabel(BuildContext context) => switch (this) {
    < 1 => 'Smaller',
    1 => 'As the ${deviceName(context)} has them',
    < 1.2 => 'Bigger',
    _ => 'Biggest',
  };
}

/// Picks the app's main color, light or dark, and how big its words are.
/// The app changes as they're picked.
class LookScreen extends StatelessWidget {
  const LookScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<LookViewModel>();
    final look = viewModel.look;
    final theme = Theme.of(context);
    final texts = theme.textTheme;
    final own = look.color != null && !lookColors.containsKey(look.color);
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(text, style: texts.titleMedium),
    );
    return Scaffold(
      appBar: AppBar(title: const ScreenTitle('Colors and words')),
      body: ListView(
        padding:
            const EdgeInsets.only(bottom: 32) +
            MediaQuery.paddingOf(context).copyWith(top: 0),
        children: [
          heading('Main color'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              "Buttons and what's picked take this color. Words stay plain, "
              'easy to read, and notebooks keep the covers you gave them.',
              style: texts.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(
              spacing: 4,
              runSpacing: 12,
              children: [
                _ColorOption(
                  label: 'Lilac',
                  colors: const [AppTheme.lilac, AppTheme.blush],
                  selected: look.color == null,
                  onTap: () => viewModel.setColor(null),
                ),
                for (final MapEntry(key: color, value: label)
                    in lookColors.entries)
                  _ColorOption(
                    label: label,
                    colors: [Color(color)],
                    selected: look.color == color,
                    onTap: () => viewModel.setColor(color),
                  ),
                _ColorOption(
                  label: 'Your own',
                  colors: [if (own) Color(look.color!)],
                  selected: own,
                  onTap: () async {
                    final color = await showColorChoice(
                      context,
                      initial: look.color ?? 0xFF6E4F80,
                      title: 'Main color',
                    );
                    if (color != null) await viewModel.setColor(color);
                  },
                ),
              ],
            ),
          ),
          heading('Light or dark'),
          RadioGroup<DarkLook>(
            groupValue: look.dark,
            onChanged: (dark) {
              if (dark != null) viewModel.setDark(dark);
            },
            child: Column(
              children: [
                const RadioListTile(
                  value: DarkLook.never,
                  title: Text('Light'),
                  secondary: Icon(LucideIcons.sun),
                ),
                const RadioListTile(
                  value: DarkLook.always,
                  title: Text('Dark'),
                  subtitle: Text('Easier on the eyes at night'),
                  secondary: Icon(LucideIcons.moon),
                ),
                RadioListTile(
                  value: DarkLook.withPhone,
                  title: Text('Like the ${deviceName(context)}'),
                  subtitle: Text('Dark while the ${deviceName(context)} is'),
                  secondary: Icon(deviceIcon(context)),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Pages keep their own paper color.',
              style: texts.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          heading('Word size'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                const Icon(LucideIcons.aLargeSmall, size: 18),
                Expanded(
                  child: Slider(
                    value: AppLook.wordSizes.indexOf(look.wordSize).toDouble(),
                    max: AppLook.wordSizes.length - 1.0,
                    divisions: AppLook.wordSizes.length - 1,
                    label: look.wordSize.wordSizeLabel(context),
                    semanticFormatterCallback: (value) =>
                        AppLook.wordSizes[value.round()].wordSizeLabel(context),
                    onChanged: (value) =>
                        viewModel.setWordSize(AppLook.wordSizes[value.round()]),
                  ),
                ),
                const Icon(LucideIcons.aLargeSmall, size: 30),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      look.wordSize.wordSizeLabel(context),
                      style: texts.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "The app's words look like this. What's written on "
                      'pages stays as it is.',
                      style: texts.bodyLarge,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A round sample of a main color with its name under it, ringed when
/// [selected]. With no [colors], a palette to pick one from.
class _ColorOption extends StatelessWidget {
  const _ColorOption({
    required this.label,
    required this.colors,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final List<Color> colors;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final first = colors.isEmpty ? null : colors.first;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: 76,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: first ?? scheme.surfaceContainerHighest,
                    gradient: colors.length > 1
                        ? LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: colors,
                          )
                        : null,
                    border: Border.all(
                      color: selected
                          ? scheme.onSurface
                          : scheme.outlineVariant,
                      width: selected ? 3 : 1,
                    ),
                  ),
                  child: selected
                      ? Icon(
                          LucideIcons.check,
                          size: 22,
                          color: textOn(first ?? scheme.surface),
                        )
                      : first == null
                      ? Icon(LucideIcons.palette, color: scheme.onSurface)
                      : null,
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
