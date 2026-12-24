import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/subject_repository.dart';
import '../../../domain/models/subject.dart';
import '../../core/color_choice.dart';
import '../../core/layout/window_size.dart';
import '../view_models/subjects_view_model.dart';

/// Opens the list of subjects, to add, rename, recolor, reorder or delete
/// them.
Future<void> showSubjectsSheet(BuildContext context) {
  final repository = context.read<SubjectRepository>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => ChangeNotifierProvider(
      create: (_) => SubjectsViewModel(repository),
      child: const _SubjectsList(),
    ),
  );
}

/// Opens the form for [subject], or for a new one in [color], and saves
/// what the user did. Returns the subject saved, if one was.
Future<Subject?> editSubject(
  BuildContext context,
  SubjectsViewModel viewModel, {
  Subject? subject,
}) async {
  final edit = await showDialog<_SubjectEdit>(
    context: context,
    builder: (context) =>
        _SubjectDialog(subject: subject, color: viewModel.nextColor),
  );
  switch (edit) {
    case _SaveSubject(:final subject):
      return viewModel.save(subject);
    case _DeleteSubject() when subject != null:
      await viewModel.delete(subject.id);
    case _DeleteSubject() || null:
      break;
  }
  return null;
}

class _SubjectsList extends StatelessWidget {
  const _SubjectsList();

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<SubjectsViewModel>();
    final theme = Theme.of(context);
    final subjects = viewModel.subjects;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text('Subjects', style: theme.textTheme.titleLarge),
                ),
                TextButton.icon(
                  onPressed: viewModel.canAdd
                      ? () => editSubject(context, viewModel)
                      : null,
                  icon: const Icon(LucideIcons.plus),
                  label: const Text('New subject'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(
              'Pick one when you start the study timer to see your time by '
              'subject. Drag to reorder.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          if (!viewModel.isLoading && subjects.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'No subjects yet. Add one, or make them from your class '
                'schedule.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
            ),
          Expanded(
            child: ReorderableListView.builder(
              scrollController: scroll,
              buildDefaultDragHandles: false,
              padding: EdgeInsets.fromLTRB(
                8,
                0,
                8,
                24 + coveredBottom(context),
              ),
              itemCount: subjects.length,
              onReorderItem: viewModel.move,
              itemBuilder: (context, index) {
                final subject = subjects[index];
                return ListTile(
                  key: ValueKey(subject.id),
                  leading: ColorDot(
                    color: subject.color,
                    size: 28,
                    onTap: () async {
                      final color = await showColorChoice(
                        context,
                        initial: subject.color,
                        title: subject.name,
                      );
                      if (color != null) {
                        await viewModel.save(subject.copyWith(color: color));
                      }
                    },
                  ),
                  title: Text(subject.name),
                  subtitle: subject.code.isEmpty ? null : Text(subject.code),
                  onTap: () =>
                      editSubject(context, viewModel, subject: subject),
                  trailing: ReorderableDragStartListener(
                    index: index,
                    child: const Padding(
                      padding: EdgeInsets.all(8),
                      child: Icon(LucideIcons.gripVertical),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

sealed class _SubjectEdit {
  const _SubjectEdit();
}

class _SaveSubject extends _SubjectEdit {
  const _SaveSubject(this.subject);

  final Subject subject;
}

class _DeleteSubject extends _SubjectEdit {
  const _DeleteSubject();
}

/// The name, code and color of [subject], or of a new one in [color].
class _SubjectDialog extends StatefulWidget {
  const _SubjectDialog({required this.subject, required this.color});

  final Subject? subject;
  final int color;

  @override
  State<_SubjectDialog> createState() => _SubjectDialogState();
}

class _SubjectDialogState extends State<_SubjectDialog> {
  late final _name = TextEditingController(text: widget.subject?.name ?? '');
  late final _code = TextEditingController(text: widget.subject?.code ?? '');
  late int _color = widget.subject?.color ?? widget.color;

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final subject =
        widget.subject ?? Subject(id: '', name: name, color: _color);
    Navigator.pop(
      context,
      _SaveSubject(
        subject.copyWith(name: name, color: _color, code: _code.text),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final subject = widget.subject;
    return AlertDialog(
      title: Text(subject == null ? 'New subject' : 'Edit subject'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                ColorDot(
                  color: _color,
                  onTap: () async {
                    final color = await showColorChoice(
                      context,
                      initial: _color,
                    );
                    if (color != null) setState(() => _color = color);
                  },
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _name,
                    autofocus: subject == null,
                    maxLength: Subject.maxNameLength,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Name',
                      hintText: 'Math, Biology…',
                      counterText: '',
                    ),
                    onSubmitted: (_) => _save(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _code,
              maxLength: Subject.maxCodeLength,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Code (optional)',
                hintText: 'IT-133',
                counterText: '',
              ),
              onSubmitted: (_) => _save(),
            ),
          ],
        ),
      ),
      actions: [
        if (subject != null)
          TextButton(
            onPressed: () async {
              final sure = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text('Delete "${subject.name}"?'),
                  content: const Text(
                    'The time you studied it stays in your totals.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Delete'),
                    ),
                  ],
                ),
              );
              if (sure == true && context.mounted) {
                Navigator.pop(context, const _DeleteSubject());
              }
            },
            child: const Text('Delete'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
