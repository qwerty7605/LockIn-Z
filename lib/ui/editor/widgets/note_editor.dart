import 'package:material_ui/material_ui.dart';

/// Opens a sticky note saying [text], or a new one if that's empty, to read
/// and change. Returns what it says then, empty to throw it away, or null if
/// it stays as it is. Going back or tapping outside keeps what was typed.
Future<String?> showNoteEditor(BuildContext context, {String text = ''}) =>
    showDialog<String>(
      context: context,
      builder: (context) => _NoteEditor(text: text),
    );

class _NoteEditor extends StatefulWidget {
  const _NoteEditor({required this.text});

  final String text;

  @override
  State<_NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<_NoteEditor> {
  late final _words = TextEditingController(text: widget.text);

  bool get _isNew => widget.text.isEmpty;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  void _close() {
    final said = _words.text.trim();
    Navigator.pop(context, said == widget.text.trim() ? null : said);
  }

  @override
  Widget build(BuildContext context) => PopScope<String>(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _close();
    },
    child: AlertDialog(
      title: const Text('Sticky note'),
      content: SizedBox(
        width: 480,
        child: TextField(
          controller: _words,
          // One that's there is opened to be read.
          autofocus: _isNew,
          minLines: 4,
          maxLines: 14,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            hintText: 'What do you want to remember?',
          ),
        ),
      ),
      actions: [
        if (_isNew)
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          )
        else
          TextButton(
            onPressed: () => Navigator.pop(context, ''),
            child: const Text('Delete note'),
          ),
        TextButton(onPressed: _close, child: Text(_isNew ? 'Add' : 'Done')),
      ],
    ),
  );
}
