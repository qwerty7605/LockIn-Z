import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/subject.dart';
import '../../core/keyboard.dart';

/// One of the user's subjects to pick, each with its color, from a list that
/// opens over the field. It takes one line, however many there are.
class SubjectField extends StatelessWidget {
  const SubjectField({
    super.key,
    required this.subjects,
    required this.picked,
    required this.onPicked,
    this.label = 'Subject',
    this.none = 'None',
  });

  final List<Subject> subjects;

  /// The ID of the subject picked, or null for [none].
  final String? picked;
  final ValueChanged<String?> onPicked;

  final String label;

  /// What not picking one is called.
  final String none;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String?>(
    initialValue: picked,
    isExpanded: true,
    decoration: InputDecoration(
      labelText: label,
      prefixIcon: const Icon(LucideIcons.bookOpen),
    ),
    items: [
      DropdownMenuItem(value: null, child: Text(none)),
      for (final subject in subjects)
        DropdownMenuItem(
          value: subject.id,
          child: Row(
            children: [
              CircleAvatar(backgroundColor: Color(subject.color), radius: 6),
              const SizedBox(width: 8),
              Expanded(
                child: Text(subject.name, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
    ],
    onTap: closeKeyboard,
    onChanged: onPicked,
  );
}
