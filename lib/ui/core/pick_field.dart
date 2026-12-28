import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'keyboard.dart';
import 'problem_text.dart';

/// A field for something that's picked and not typed, such as a date. It
/// looks like the fields to type in, with [text] in it, and a tap opens what
/// to pick from.
class PickField extends StatelessWidget {
  const PickField({
    super.key,
    required this.label,
    required this.text,
    this.icon,
    this.helper,
    this.problem,
    this.isWrong = false,
    required this.onTap,
    this.onClear,
    this.clearLabel,
  }) : assert(onClear == null || clearLabel != null, 'Say what ✕ does');

  final String label;

  /// What's picked, in words.
  final String text;
  final IconData? icon;

  /// More about what's picked, under the field.
  final String? helper;

  /// What's wrong with what's picked, in place of [helper].
  final String? problem;

  /// Whether something is wrong with it that's told elsewhere.
  final bool isWrong;
  final VoidCallback? onTap;

  /// Has nothing picked, with an ✕ in the field; null for no ✕.
  final VoidCallback? onClear;

  /// What the ✕ does, in words.
  final String? clearLabel;

  @override
  Widget build(BuildContext context) {
    final onTap = this.onTap;
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        onTap: onTap == null
            ? null
            : () {
                closeKeyboard();
                onTap();
              },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: icon == null ? null : Icon(icon),
            suffixIcon: onClear == null
                ? null
                : IconButton(
                    tooltip: clearLabel,
                    onPressed: onClear,
                    icon: const Icon(LucideIcons.x),
                  ),
            helperText: helper,
            helperMaxLines: 3,
            error: problemIn(problem),
            enabledBorder: isWrong ? wrongBorder(context) : null,
            enabled: onTap != null,
          ),
          child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
        ),
      ),
    );
  }
}
