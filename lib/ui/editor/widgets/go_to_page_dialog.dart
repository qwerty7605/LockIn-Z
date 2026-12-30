import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Asks which of a notebook's [pageCount] pages to show. Returns its index, or
/// null if the user cancels.
Future<int?> showGoToPage(BuildContext context, {required int pageCount}) =>
    showDialog<int>(
      context: context,
      builder: (context) => _GoToPageDialog(pageCount: pageCount),
    );

class _GoToPageDialog extends StatefulWidget {
  const _GoToPageDialog({required this.pageCount});

  final int pageCount;

  @override
  State<_GoToPageDialog> createState() => _GoToPageDialogState();
}

class _GoToPageDialogState extends State<_GoToPageDialog> {
  final _number = TextEditingController();

  /// The page typed, or null while it isn't one of the notebook's.
  int? get _index {
    final number = int.tryParse(_number.text);
    return number == null || number < 1 || number > widget.pageCount
        ? null
        : number - 1;
  }

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final index = _index;
    return AlertDialog(
      title: const Text('Go to page'),
      content: TextField(
        controller: _number,
        autofocus: true,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.go,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter('${widget.pageCount}'.length),
        ],
        decoration: InputDecoration(
          labelText: 'Page',
          helperText: '1 to ${widget.pageCount}',
        ),
        onChanged: (_) => setState(() {}),
        // Keeps the keyboard while there's no such page.
        onEditingComplete: () {
          if (_index case final index?) Navigator.of(context).pop(index);
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: index == null
              ? null
              : () => Navigator.of(context).pop(index),
          child: const Text('Go'),
        ),
      ],
    );
  }
}
