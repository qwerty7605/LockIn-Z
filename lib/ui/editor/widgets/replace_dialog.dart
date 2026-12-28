import 'package:material_ui/material_ui.dart';

/// What to replace, and by what.
typedef Replacing = ({String find, String to, bool matchCase, bool wholeWords});

/// Asks what typed words to replace, starting from [find], and by what. Null
/// if cancelled.
Future<Replacing?> askReplacing(BuildContext context, {String find = ''}) =>
    showDialog<Replacing>(
      context: context,
      builder: (context) => _ReplaceDialog(find: find),
    );

class _ReplaceDialog extends StatefulWidget {
  const _ReplaceDialog({required this.find});

  final String find;

  @override
  State<_ReplaceDialog> createState() => _ReplaceDialogState();
}

class _ReplaceDialogState extends State<_ReplaceDialog> {
  late final _find = TextEditingController(text: widget.find.trim());
  final _to = TextEditingController();
  bool _matchCase = false;
  bool _wholeWords = false;

  /// The most letters of either.
  static const _most = 200;

  @override
  void dispose() {
    _find.dispose();
    _to.dispose();
    super.dispose();
  }

  void _done() {
    if (_find.text.trim().isEmpty) return;
    Navigator.pop(context, (
      find: _find.text,
      to: _to.text,
      matchCase: _matchCase,
      wholeWords: _wholeWords,
    ));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Find and replace'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _find,
          autofocus: widget.find.trim().isEmpty,
          maxLength: _most,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Find',
            border: OutlineInputBorder(),
            counterText: '',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _to,
          autofocus: widget.find.trim().isNotEmpty,
          maxLength: _most,
          decoration: const InputDecoration(
            labelText: 'Replace with',
            border: OutlineInputBorder(),
            counterText: '',
          ),
          onSubmitted: (_) => _done(),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: const Text('Whole words only'),
          value: _wholeWords,
          onChanged: (value) => setState(() => _wholeWords = value ?? false),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: const Text('Same capital letters'),
          value: _matchCase,
          onChanged: (value) => setState(() => _matchCase = value ?? false),
        ),
        Text(
          'Changes what you typed, on every page. Handwriting and the words '
          'of PDFs stay as they are.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: _find.text.trim().isEmpty ? null : _done,
        child: const Text('Replace all'),
      ),
    ],
  );
}
