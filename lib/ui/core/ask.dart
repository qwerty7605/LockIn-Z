import 'package:material_ui/material_ui.dart';

/// Asks before something that's hard to undo, or that may not be meant.
/// Returns whether the user tapped [yes], which says what it does, so the
/// answer is clear without reading the question.
Future<bool> ask(
  BuildContext context, {
  required String title,
  String? text,
  required String yes,
  String no = 'Cancel',
}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: text == null ? null : Text(text),
      // Scrolls where big words need more than a phone on its side has.
      scrollable: true,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(no),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(yes),
        ),
      ],
    ),
  );
  return answer ?? false;
}
