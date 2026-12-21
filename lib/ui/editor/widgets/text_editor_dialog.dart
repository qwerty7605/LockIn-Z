import 'package:material_ui/material_ui.dart';

/// Lets the user change [text], or type new text if it's empty, and returns
/// it, or null if they cancel or change nothing. Going back or tapping
/// outside keeps what they typed: only Cancel throws it away.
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

  /// Whether what's typed differs from what was there, spaces aside.
  bool get _changed => _controller.text.trim() != widget.text.trim();

  @override
  Widget build(BuildContext context) => PopScope<String>(
    // Typing can take a while, so a stray tap shouldn't lose it.
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) Navigator.pop(context, _changed ? _controller.text : null);
    },
    child: _dialog(context),
  );

  Widget _dialog(BuildContext context) => AlertDialog(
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
