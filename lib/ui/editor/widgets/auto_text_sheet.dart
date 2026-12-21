import 'package:material_ui/material_ui.dart';

import '../../../domain/models/text_preferences.dart';
import '../view_models/editor_view_model.dart';
import 'text_choices.dart';

/// Opens the settings for turning writing into text by itself.
Future<void> showAutoTextSheet(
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
    builder: (context, _) => _AutoTextSheet(viewModel: viewModel),
  ),
);

class _AutoTextSheet extends StatefulWidget {
  const _AutoTextSheet({required this.viewModel});

  final EditorViewModel viewModel;

  @override
  State<_AutoTextSheet> createState() => _AutoTextSheetState();
}

class _AutoTextSheetState extends State<_AutoTextSheet> {
  /// Whether the language is on the device; null while that's checked.
  bool? _ready;
  bool _downloading = false;
  String? _problem;

  /// Counts checks, so one for a language picked before is dropped.
  int _checks = 0;

  /// Pauses go up in tenths of a second.
  static const _step = 100;

  EditorViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check({bool download = false}) async {
    final check = ++_checks;
    final language = handwritingLanguage(_viewModel).name;
    setState(() {
      _downloading = download;
      _problem = null;
      if (!download) _ready = null;
    });
    var ready = false;
    String? problem;
    try {
      if (download) await _viewModel.downloadHandwriting();
      ready = await _viewModel.canReadHandwriting();
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'editor',
        ),
      );
      if (download) {
        problem =
            "Couldn't download $language. Check your internet connection, "
            'then try again.';
      }
    }
    if (!mounted || check != _checks) return;
    setState(() {
      _ready = ready;
      _downloading = false;
      _problem = problem;
    });
  }

  @override
  Widget build(BuildContext context) {
    final texts = Theme.of(context).textTheme;
    final text = _viewModel.textPreferences;
    final language = handwritingLanguage(_viewModel).name;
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
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              title: const Text('Turn my writing into text'),
              subtitle: const Text(
                'Write with the pen, pencil or brush, then pause. Your '
                'writing becomes text by itself. Undo brings your writing '
                'back. Turn this off to draw.',
              ),
              value: text.auto,
              onChanged: _viewModel.setAutoText,
            ),
            if (text.auto) ...[
              if (_ready == false || _downloading)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_problem case final problem?)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            problem,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      _downloading
                          ? TextBusy('Downloading $language…')
                          : LanguageDownload(
                              language: language,
                              onDownload: () => _check(download: true),
                            ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
                child: TextChoices(
                  viewModel: _viewModel,
                  onLanguageChanged: _check,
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
