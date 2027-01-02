import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../domain/models/text_preferences.dart';
import '../../core/sheet.dart';
import '../../handwriting/widgets/handwriting_sheet.dart';
import '../view_models/writing_settings.dart';
import 'text_choices.dart';

/// Turns on that writing becomes text by itself.
///
/// Its language has to be on the device for that. If it isn't, this says so
/// at once and asks to download it, and it stays off until that's done:
/// otherwise the user would write, and nothing would happen.
Future<void> turnOnAutoText(
  BuildContext context,
  WritingSettings viewModel,
) async {
  final canRead = await _askForLanguage(
    context,
    viewModel,
    why: 'To turn your writing into text,',
  );
  if (canRead) viewModel.setAutoText(true);
}

/// Returns whether [language], the picked one if none is given, can be read,
/// after asking to download it if it isn't on the device. The user may pick
/// another one there, which [viewModel] takes over.
Future<bool> _askForLanguage(
  BuildContext context,
  WritingSettings viewModel, {
  required String why,
  String? language,
}) async {
  // What was tapped may be gone by the time it's known: a pen's options close
  // as soon as the user starts to write.
  final navigator = Navigator.of(context);
  final page = ModalRoute.of(context);
  bool isOpen() => navigator.mounted && (page?.isActive ?? true);
  var canRead = false;
  try {
    canRead = await viewModel.canReadHandwriting(language: language);
  } catch (error, stackTrace) {
    _report(error, stackTrace);
  }
  if (!navigator.mounted || !isOpen()) return false;
  if (canRead) return true;
  final downloaded = await showHandwritingSheet(
    navigator.context,
    why: why,
    language: language,
  );
  if (downloaded != true || !isOpen()) return false;
  await viewModel.reloadTextPreferences();
  return isOpen();
}

void _report(Object error, StackTrace stackTrace) => FlutterError.reportError(
  FlutterErrorDetails(exception: error, stack: stackTrace, library: 'editor'),
);

/// Opens the settings for turning writing into text by itself.
Future<void> showAutoTextSheet(
  BuildContext context,
  WritingSettings viewModel,
) => showSheet<void>(
  context,
  // The sheet is outside the view model's provider, so it listens to it
  // directly.
  builder: (context) => ListenableBuilder(
    listenable: viewModel,
    builder: (context, _) => _AutoTextSheet(viewModel: viewModel),
  ),
);

class _AutoTextSheet extends StatefulWidget {
  const _AutoTextSheet({required this.viewModel});

  final WritingSettings viewModel;

  @override
  State<_AutoTextSheet> createState() => _AutoTextSheetState();
}

class _AutoTextSheetState extends State<_AutoTextSheet> {
  /// Whether the user is being asked for a language, so a second tap doesn't
  /// ask twice.
  bool _asking = false;

  /// Counts the languages picked, so the list goes back to the one that's
  /// read if another one wasn't downloaded.
  int _picks = 0;

  /// Pauses go up in tenths of a second.
  static const _step = 100;

  WritingSettings get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    unawaited(_checkLanguage());
  }

  /// Shows it as off if its language isn't on the device, such as after the
  /// settings came back from a backup. Turning it on asks for that.
  Future<void> _checkLanguage() async {
    if (!_viewModel.textPreferences.auto) return;
    try {
      final canRead = await _viewModel.canReadHandwriting();
      if (!canRead && mounted && !_asking) _viewModel.setAutoText(false);
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  Future<void> _switch(bool on) async {
    if (!on) return _viewModel.setAutoText(false);
    if (_asking) return;
    _asking = true;
    await turnOnAutoText(context, _viewModel);
    _asking = false;
  }

  /// Reads another language from now on, once it's on the device.
  Future<void> _pickLanguage(String tag) async {
    if (_asking) return;
    _asking = true;
    final before = _viewModel.textPreferences.language;
    final canRead = await _askForLanguage(
      context,
      _viewModel,
      why: 'To read your writing in another language,',
      language: tag,
    );
    _asking = false;
    if (!mounted) return;
    // One that was just downloaded is picked already, maybe yet another.
    if (canRead && _viewModel.textPreferences.language == before) {
      _viewModel.setHandwritingLanguage(tag);
    }
    setState(() => _picks++);
  }

  @override
  Widget build(BuildContext context) {
    final texts = Theme.of(context).textTheme;
    final text = _viewModel.textPreferences;
    final pause = text.pause.inMilliseconds;
    final shortest = TextPreferences.minPause.inMilliseconds;
    final longest = TextPreferences.maxPause.inMilliseconds;
    final label = '${(pause / 1000).toStringAsFixed(1)} seconds';
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetTitle('Handwriting to text'),
            SwitchListTile(
              title: const Text('Turn my writing into text'),
              subtitle: const Text(
                'Write with the pen, pencil or brush, then pause. Your '
                'writing becomes text by itself. Undo brings your writing '
                'back. Turn this off to draw.',
              ),
              value: text.auto,
              onChanged: _switch,
            ),
            if (text.auto) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
                child: TextChoices(
                  key: ValueKey(_picks),
                  viewModel: _viewModel,
                  onLanguagePicked: _pickLanguage,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('How long to pause', style: texts.bodyLarge),
                    ),
                    Text(label, style: texts.bodyMedium),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Slider(
                  value: pause.toDouble(),
                  min: shortest.toDouble(),
                  max: longest.toDouble(),
                  divisions: (longest - shortest) ~/ _step,
                  label: label,
                  semanticFormatterCallback: (value) =>
                      'Pause for ${(value / 1000).toStringAsFixed(1)} seconds',
                  onChanged: (value) => _viewModel.setAutoTextPause(
                    Duration(milliseconds: value.round()),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
