import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/services/friends_api.dart';
import '../view_models/friends_view_model.dart';

/// Sends a name and code typed in [NameFields], and keeps what's wrong with
/// them to show there.
mixin SendsName<T extends StatefulWidget> on State<T> {
  final name = TextEditingController();
  final code = TextEditingController();
  FriendsProblem? problem;
  bool isSending = false;

  /// Runs [action] with what's typed. Returns its answer, or null if it
  /// didn't work.
  Future<bool?> send(
    Future<bool> Function(String name, String code) action,
  ) async {
    if (isSending) return null;
    setState(() {
      isSending = true;
      problem = null;
    });
    FriendsProblem? wrong;
    try {
      return await action(name.text, code.text);
    } on FriendsException catch (error) {
      wrong = error.problem;
      return null;
    } finally {
      if (mounted) {
        setState(() {
          isSending = false;
          problem = wrong;
        });
      }
    }
  }

  @override
  void dispose() {
    name.dispose();
    code.dispose();
    super.dispose();
  }
}

/// Which of [NameFields] is ready to type in at first.
enum StartIn { name, code }

/// A name and a code to type, with what's wrong under the one it's about.
class NameFields extends StatefulWidget {
  const NameFields({
    super.key,
    required this.name,
    required this.code,
    required this.nameLabel,
    required this.codeLabel,
    required this.codeHelp,
    required this.onDone,
    this.problem,
    this.startIn,
  });

  final TextEditingController name;
  final TextEditingController code;
  final String nameLabel;
  final String codeLabel;
  final String codeHelp;
  final VoidCallback onDone;
  final FriendsProblem? problem;
  final StartIn? startIn;

  @override
  State<NameFields> createState() => _NameFieldsState();
}

class _NameFieldsState extends State<NameFields> {
  final _codeFocus = FocusNode();

  static const _aboutName = {FriendsProblem.badName, FriendsProblem.nameFull};
  static const _aboutCode = {
    FriendsProblem.badCode,
    FriendsProblem.codeTaken,
    FriendsProblem.noOne,
    FriendsProblem.yourself,
  };

  @override
  void dispose() {
    _codeFocus.dispose();
    super.dispose();
  }

  /// A # ends the name, so `Mia#PH1` can be typed there, or pasted as the
  /// friend copied it.
  void _splitCode(String text) {
    final at = text.indexOf('#');
    if (at < 0) return;
    final code = RegExp('^[A-Za-z0-9]+')
        .stringMatch(text.substring(at + 1).trimLeft());
    widget.name.text = text.substring(0, at).trim();
    if (code != null) widget.code.text = code.toUpperCase();
    _codeFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final problem = widget.problem;
    final text = problem == null ? null : friendsProblemText(problem);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Room for the label, which a dialog cuts off otherwise.
        const SizedBox(height: 8),
        TextField(
          controller: widget.name,
          autofocus: widget.startIn == StartIn.name,
          maxLength: 24,
          // Not cut to that, or a name and code pasted together would be.
          maxLengthEnforcement: MaxLengthEnforcement.none,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: widget.nameLabel,
            hintText: 'Such as Mia',
            errorText: _aboutName.contains(problem) ? text : null,
            errorMaxLines: 3,
            border: const OutlineInputBorder(),
          ),
          onChanged: _splitCode,
        ),
        const SizedBox(height: 8),
        TextField(
          controller: widget.code,
          focusNode: _codeFocus,
          autofocus: widget.startIn == StartIn.code,
          maxLength: 5,
          autocorrect: false,
          enableSuggestions: false,
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.done,
          inputFormatters: [
            FilteringTextInputFormatter.deny(RegExp('^.*#')),
            FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
            TextInputFormatter.withFunction(
              (_, typed) => typed.copyWith(text: typed.text.toUpperCase()),
            ),
          ],
          decoration: InputDecoration(
            labelText: widget.codeLabel,
            prefixText: '#',
            helperText: widget.codeHelp,
            helperMaxLines: 3,
            errorText: _aboutCode.contains(problem) ? text : null,
            errorMaxLines: 3,
            border: const OutlineInputBorder(),
          ),
          onSubmitted: (_) => widget.onDone(),
        ),
        if (text != null &&
            !_aboutName.contains(problem) &&
            !_aboutCode.contains(problem))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              text,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    );
  }
}

/// Asks for a name and code and sends them with [onSend], staying open to
/// say what's wrong until it works. Closes with its answer.
class NameDialog extends StatefulWidget {
  const NameDialog({
    super.key,
    required this.title,
    required this.confirm,
    required this.nameLabel,
    required this.codeLabel,
    required this.codeHelp,
    required this.onSend,
    this.name = '',
    this.code = '',
    this.startIn = StartIn.name,
  });

  final String title;
  final String confirm;
  final String nameLabel;
  final String codeLabel;
  final String codeHelp;
  final Future<bool> Function(String name, String code) onSend;

  /// What's there to begin with.
  final String name;
  final String code;
  final StartIn startIn;

  @override
  State<NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<NameDialog> with SendsName {
  @override
  void initState() {
    super.initState();
    name.text = widget.name;
    // Selected, so typing replaces it.
    code.value = TextEditingValue(
      text: widget.code,
      selection: TextSelection(baseOffset: 0, extentOffset: widget.code.length),
    );
  }

  Future<void> _done() async {
    final answer = await send(widget.onSend);
    if (answer != null && mounted) Navigator.pop(context, answer);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: SizedBox(
        width: 360,
        child: NameFields(
          name: name,
          code: code,
          nameLabel: widget.nameLabel,
          codeLabel: widget.codeLabel,
          codeHelp: widget.codeHelp,
          problem: problem,
          startIn: widget.startIn,
          onDone: _done,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: isSending ? null : _done,
          child: Text(widget.confirm),
        ),
      ],
    );
  }
}
