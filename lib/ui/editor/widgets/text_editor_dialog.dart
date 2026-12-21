import 'package:material_ui/material_ui.dart';

/// Lets the user change [text], or type new text if it's empty, and returns
/// it, or null if they cancel.
Future<String?> showTextEditor(BuildContext context, {String text = ''}) =>
    showDialog<String>(
      context: context,
      builder: (context) => _TextEditor(text: text),
    );

class _TextEditor extends StatefulWidget {
  const _TextEditor({required this.text});

  final String text;

  @override
  State<_TextEditor> createState() => _TextEditorState();
}

class _TextEditorState extends State<_TextEditor> {
  late final _controller = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.text.isEmpty ? 'Add text' : 'Edit text'),
    content: SizedBox(
      width: 480,
      child: TextField(
        controller: _controller,
        autofocus: true,
        minLines: 3,
        maxLines: 10,
        keyboardType: TextInputType.multiline,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(border: OutlineInputBorder()),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, _controller.text),
        child: Text(widget.text.isEmpty ? 'Add' : 'Save'),
      ),
    ],
  );
}
