import 'package:material_ui/material_ui.dart';

import '../../../domain/models/notebook.dart';
import '../../../domain/models/notebook_file.dart';

/// Asks for a name for a notebook, or for a folder with [hint]. Returns null
/// if the user cancels.
Future<String?> showNotebookNameDialog(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String initialName = '',
  String hint = Notebook.defaultTitle,
  int maxLength = 100,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _NotebookNameDialog(
      title: title,
      confirmLabel: confirmLabel,
      initialName: initialName,
      hint: hint,
      maxLength: maxLength,
    ),
  );
}

/// Asks what to do with the notebooks from a file that are here already,
/// [existing]: replace them with the file's copies, or keep both. Returns
/// null if the user cancels.
Future<ExistingNotebooks?> askAboutExistingNotebooks(
  BuildContext context,
  List<NotebookFileEntry> existing, {
  String source = 'file',
}) {
  final String title;
  final String message;
  if (existing case [final notebook]) {
    final here = notebook.existing!;
    title = 'Replace "${here.title}"?';
    final newer = switch (notebook.updatedAt.compareTo(here.updatedAt)) {
      > 0 => "The $source's copy is newer.",
      < 0 => 'The copy here is newer.',
      _ => 'Both were last changed at the same time.',
    };
    message =
        '"${here.title}" is already here. Replace it with the copy in the '
        '$source, or keep both? $newer';
  } else {
    title = 'Replace ${existing.length} notebooks?';
    message =
        '${existing.length} of these notebooks are already here. Replace '
        'them with the copies in the $source, or keep both?';
  }
  return showDialog<ExistingNotebooks>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, ExistingNotebooks.keepBoth),
          child: const Text('Keep both'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, ExistingNotebooks.replace),
          child: const Text('Replace'),
        ),
      ],
    ),
  );
}

class _NotebookNameDialog extends StatefulWidget {
  const _NotebookNameDialog({
    required this.title,
    required this.confirmLabel,
    required this.initialName,
    required this.hint,
    required this.maxLength,
  });

  final String title;
  final String confirmLabel;
  final String initialName;
  final String hint;
  final int maxLength;

  @override
  State<_NotebookNameDialog> createState() => _NotebookNameDialogState();
}

class _NotebookNameDialogState extends State<_NotebookNameDialog> {
  // The current name starts selected, so typing replaces it.
  late final _controller = TextEditingController(text: widget.initialName)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.initialName.length,
    );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => Navigator.pop(context, _controller.text);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: widget.maxLength,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: 'Name', hintText: widget.hint),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(onPressed: _submit, child: Text(widget.confirmLabel)),
      ],
    );
  }
}
