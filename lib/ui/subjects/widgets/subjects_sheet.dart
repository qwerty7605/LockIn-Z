import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/subject_repository.dart';
import '../../../domain/models/subject.dart';
import '../../core/ask.dart';
import '../../core/color_choice.dart';
import '../../core/layout/window_size.dart';
import '../../core/name_field.dart';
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
    builder: (context) => _SubjectDialog(
      subject: subject,
      color: viewModel.nextColor,
      others: [
        for (final other in viewModel.subjects)
          if (other.id != subject?.id) other.name,
      ],
    ),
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
  const _SubjectDialog({
    required this.subject,
    required this.color,
    required this.others,
  });

  final Subject? subject;
  final int color;

  /// The other subjects' names, which it can't have.
  final List<String> others;

  @override
  State<_SubjectDialog> createState() => _SubjectDialogState();
}

class _SubjectDialogState extends State<_SubjectDialog> {
  late final _name = TextEditingController(text: widget.subject?.name ?? '');
  late final _code = TextEditingController(text: widget.subject?.code ?? '');
  late int _color = widget.subject?.color ?? widget.color;
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  /// What's wrong with the name; not with one it had already.
  String? get _wrong => _name.text.trim() == widget.subject?.name
      ? null
      : nameProblem(_name.text, others: widget.others);

  void _save() {
    final name = _name.text.trim();
    if (_wrong case final wrong?) {
      setState(() => _problem = wrong);
      return;
    }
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
            // Room for the label, which a dialog cuts off otherwise.
            const SizedBox(height: 8),
            NameField(
              controller: _name,
              color: _color,
              onColor: (color) => setState(() => _color = color),
              autofocus: subject == null,
              maxLength: Subject.maxNameLength,
              capitalization: TextCapitalization.words,
              hint: 'Math, Biology…',
              problem: _problem,
              onChanged: (_) {
                if (_problem != null) setState(() => _problem = _wrong);
              },
              onDone: _save,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _code,
              maxLength: Subject.maxCodeLength,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Code',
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
              final sure = await ask(
                context,
                title: 'Delete "${subject.name}"?',
                text: 'The time you studied it stays in your totals.',
                yes: 'Delete',
              );
              if (sure && context.mounted) {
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
