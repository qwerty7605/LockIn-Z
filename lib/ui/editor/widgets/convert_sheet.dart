import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/text_font.dart';
import '../../../domain/models/text_preferences.dart';
import '../../fonts/widgets/font_sheet.dart';
import '../view_models/editor_view_model.dart';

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

  HandwritingLanguage get _language => handwritingLanguages.firstWhere(
    (language) => language.tag == _viewModel.textPreferences.language,
  );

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

  Future<void> _pickFont() async {
    final picked = await showFontSheet(
      context,
      current: _viewModel.textPreferences.font,
    );
    if (picked != null) _viewModel.setDefaultFont(picked.key);
  }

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
    final font = _viewModel.textPreferences.font;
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
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DropdownMenu<String>(
                  label: const Text('I wrote in'),
                  leadingIcon: const Icon(LucideIcons.languages),
                  width: 250,
                  menuHeight: 320,
                  requestFocusOnTap: false,
                  initialSelection: _language.tag,
                  dropdownMenuEntries: [
                    for (final language in handwritingLanguages)
                      DropdownMenuEntry(
                        value: language.tag,
                        label: language.name,
                      ),
                  ],
                  onSelected: (tag) {
                    if (tag == null || tag == _language.tag) return;
                    _viewModel.setHandwritingLanguage(tag);
                    _read();
                  },
                ),
                OutlinedButton.icon(
                  icon: const Icon(LucideIcons.type),
                  label: Text(
                    (font == null ? null : TextFont.fromKey(font)?.name) ??
                        TextFont.appName,
                  ),
                  onPressed: _pickFont,
                ),
              ],
            ),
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
                child: Row(
                  children: [
                    const SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        _step == _Step.reading
                            ? 'Reading your writing…'
                            : 'Downloading ${_language.name}…',
                      ),
                    ),
                  ],
                ),
              )
            else if (_step == _Step.needsLanguage) ...[
              Text(
                'To read ${_language.name} handwriting, the app needs a small '
                'download, once (about 20 MB). After that it works without '
                'internet, and your writing never leaves your device.',
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                icon: const Icon(LucideIcons.download),
                label: Text('Download ${_language.name}'),
                onPressed: () => _read(download: true),
              ),
            ] else ...[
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
