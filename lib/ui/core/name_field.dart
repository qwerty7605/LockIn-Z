import 'package:material_ui/material_ui.dart';

import 'color_choice.dart';
import 'keyboard.dart';
import 'problem_text.dart';

/// What's wrong with [name], in words; null if nothing is. A name has to be
/// there, and can't be one [others] have, whatever is in capitals.
String? nameProblem(String name, {Iterable<String> others = const []}) {
  final typed = name.trim().toLowerCase();
  if (typed.isEmpty) return 'Type a name.';
  for (final other in others) {
    if (other.trim().toLowerCase() == typed) {
      return 'You already have "${other.trim()}".';
    }
  }
  return null;
}

/// A field for the name of something that has a color too, such as a subject.
/// The color is a dot in it, to tap for another one.
class NameField extends StatelessWidget {
  const NameField({
    super.key,
    required this.controller,
    required this.color,
    required this.onColor,
    this.colorTitle = 'Color',
    this.hint,
    this.problem,
    required this.maxLength,
    this.autofocus = false,
    this.capitalization = TextCapitalization.sentences,
    this.onChanged,
    this.onDone,
  });

  final TextEditingController controller;
  final int color;
  final ValueChanged<int> onColor;

  /// What the list of colors is called.
  final String colorTitle;
  final String? hint;

  /// What's wrong with the name, in words.
  final String? problem;
  final int maxLength;
  final bool autofocus;
  final TextCapitalization capitalization;
  final ValueChanged<String>? onChanged;

  /// Called when the keyboard's done key is tapped.
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    autofocus: autofocus,
    maxLength: maxLength,
    textCapitalization: capitalization,
    decoration: InputDecoration(
      labelText: 'Name',
      hintText: hint,
      counterText: '',
      prefixIcon: IconButton(
        tooltip: colorTitle,
        icon: ColorDot(color: color, size: 24),
        onPressed: () async {
          closeKeyboard();
          final picked = await showColorChoice(
            context,
            initial: color,
            title: colorTitle,
          );
          if (picked != null) onColor(picked);
        },
      ),
      error: problemIn(problem),
    ),
    onChanged: onChanged,
    onSubmitted: onDone == null ? null : (_) => onDone!(),
  );
}
