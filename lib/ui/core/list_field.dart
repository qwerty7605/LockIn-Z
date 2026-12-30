import 'package:material_ui/material_ui.dart';

import 'keyboard.dart';
import 'problem_text.dart';

/// A field with a list to pick one thing from. The list opens over the field,
/// as wide as it is and with the same corners: left to itself, it reaches
/// further out at its end than at its start, up to the edge of a phone.
class ListField<T> extends StatelessWidget {
  const ListField({
    super.key,
    required this.label,
    this.icon,
    this.helper,
    this.isWrong = false,
    required this.picked,
    required this.items,
    this.whenPicked,
    required this.onPicked,
  });

  final String label;
  final IconData? icon;

  /// More about what's picked, under the field.
  final String? helper;

  /// Whether something is wrong with what's picked, which is told elsewhere.
  final bool isWrong;

  /// The value of the one of [items] that's in the field.
  final T picked;
  final List<DropdownMenuItem<T>> items;

  /// How each of [items] looks in the field, when that's another way than in
  /// the list.
  final List<Widget>? whenPicked;

  /// Null when nothing can be picked.
  final ValueChanged<T>? onPicked;

  @override
  Widget build(BuildContext context) {
    final onPicked = this.onPicked;
    final whenPicked = this.whenPicked;
    final theme = Theme.of(context);
    return ButtonTheme(
      alignedDropdown: true,
      child: DropdownButtonFormField<T>(
        initialValue: picked,
        isExpanded: true,
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        dropdownColor: theme.popupMenuTheme.color,
        // As in the other fields: left to itself it's bolder.
        style: theme.textTheme.bodyLarge,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: icon == null ? null : Icon(icon),
          helperText: helper,
          helperMaxLines: 3,
          enabledBorder: isWrong ? wrongBorder(context) : null,
        ),
        selectedItemBuilder: whenPicked == null ? null : (_) => whenPicked,
        items: items,
        onTap: closeKeyboard,
        onChanged: onPicked == null ? null : (value) => onPicked(value as T),
      ),
    );
  }
}
