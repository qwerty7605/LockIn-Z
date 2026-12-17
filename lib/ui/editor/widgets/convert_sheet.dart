import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/text_preferences.dart';
import '../view_models/editor_view_model.dart';
import 'text_choices.dart';

/// Reads the selected handwriting, lets the user correct what it says and
/// pick a font, and then puts the text where the writing is.
Future<void> showConvertSheet(
  BuildContext context,
  EditorViewModel viewModel,
) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  // The sheet is outside the editor's provider, so it listens to the view
  // model directly.
  builder: (context) => ListenableBuilder(
    listenable: viewModel,
    builder: (context, _) => _ConvertSheet(viewModel: viewModel),
  ),
);

enum _Step { reading, needsLanguage, downloading, done }

class _ConvertSheet extends StatefulWidget {
  const _ConvertSheet({required this.viewModel});

  final EditorViewModel viewModel;

  @override
  State<_ConvertSheet> createState() => _ConvertSheetState();
}

class _ConvertSheetState extends State<_ConvertSheet> {
  final _text = TextEditingController();
  var _step = _Step.reading;
  String? _problem;

  /// Counts readings, so one for a language picked before is dropped.
  var _readings = 0;

  EditorViewModel get _viewModel => widget.viewModel;

  HandwritingLanguage get _language => handwritingLanguage(_viewModel);

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _read({bool download = false}) async {
    final reading = ++_readings;
    void show(_Step step, {String? problem}) {
      if (!mounted || reading != _readings) return;
      setState(() {
        _step = step;
        _problem = problem;
      });
    }

    final language = _language.name;
    show(download ? _Step.downloading : _Step.reading);
    if (download) {
      try {
        await _viewModel.downloadHandwriting();
      } catch (error, stackTrace) {
        _report(error, stackTrace);
        show(
          _Step.needsLanguage,
          problem:
              "Couldn't download $language. Check your internet connection, "
              'then try again.',
        );
        return;
      }
      show(_Step.reading);
    }
    try {
      if (!await _viewModel.canReadHandwriting()) {
        show(_Step.needsLanguage);
        return;
      }
      if (reading != _readings) return;
      final said = await _viewModel.readHandwriting();
      if (!mounted || reading != _readings) return;
      _text.text = said;
      show(
        _Step.done,
        problem: said.isEmpty
            ? "Couldn't read this. Try writing bigger, or type it yourself."
            : null,
      );
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      show(
        _Step.done,
        problem: "Couldn't read the writing. You can type it yourself.",
      );
    }
  }

  void _report(Object error, StackTrace stackTrace) => FlutterError.reportError(
    FlutterErrorDetails(exception: error, stack: stackTrace, library: 'editor'),
  );

  Future<void> _copy() async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    await Clipboard.setData(ClipboardData(text: _text.text));
    navigator.pop();
    messenger.showSnackBar(const SnackBar(content: Text('Copied.')));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final busy = _step == _Step.reading || _step == _Step.downloading;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        // Above the keyboard.
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Convert to text', style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            TextChoices(viewModel: _viewModel, onLanguageChanged: _read),
            const SizedBox(height: 12),
            if (_problem case final problem?)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  problem,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            if (busy)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: TextBusy(
                  _step == _Step.reading
                      ? 'Reading your writing…'
                      : 'Downloading ${_language.name}…',
                ),
              )
            else if (_step == _Step.needsLanguage)
              LanguageDownload(
                language: _language.name,
                onDownload: () => _read(download: true),
              )
            else ...[
              TextField(
                controller: _text,
                minLines: 3,
                maxLines: 8,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Fix any mistakes here',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              ValueListenableBuilder(
                valueListenable: _text,
                builder: (context, value, _) {
                  final empty = value.text.trim().isEmpty;
                  return OverflowBar(
                    alignment: MainAxisAlignment.end,
                    overflowAlignment: OverflowBarAlignment.end,
                    spacing: 8,
                    children: [
                      TextButton.icon(
                        icon: const Icon(LucideIcons.copy),
                        label: const Text('Copy'),
                        onPressed: empty ? null : _copy,
                      ),
                      FilledButton(
                        onPressed: empty
                            ? null
                            : () {
                                _viewModel.convertHandwriting(value.text);
                                Navigator.pop(context);
                              },
                        child: const Text('Replace writing'),
                      ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
