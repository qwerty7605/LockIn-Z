import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Says what's wrong and what to do about it, under what it's about. The sign
/// is what's red: the words stay easy to read.
///
/// In a field it goes in `InputDecoration.error`, which also makes the line
/// around it red: see [problemIn].
class ProblemText extends StatelessWidget {
  const ProblemText(this.text, {super.key, this.isPage = false});

  final String text;

  /// Whether it's about the page and not a field on it: its words are as big
  /// as the page's others.
  final bool isPage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final TextTheme(:bodyMedium, :bodySmall) = theme.textTheme;
    final style = (isPage ? bodyMedium : bodySmall)?.copyWith(
      color: theme.colorScheme.onSurface,
    );
    // Beside the first line of the words, however big they are.
    final line = MediaQuery.textScalerOf(context)
        .scale((style?.fontSize ?? 12) * (style?.height ?? 1.3));
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: line,
          child: Icon(
            LucideIcons.circleAlert,
            size: 16,
            color: theme.colorScheme.error,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: style)),
      ],
    );
  }
}

/// [problem] for a field's `InputDecoration.error`; null when there's none.
Widget? problemIn(String? problem) =>
    problem == null ? null : ProblemText(problem);

/// The red line around a field when what's wrong with it is told under more
/// than that field.
InputBorder wrongBorder(BuildContext context) => OutlineInputBorder(
  borderRadius: const BorderRadius.all(Radius.circular(16)),
  borderSide: BorderSide(color: Theme.of(context).colorScheme.error),
);
