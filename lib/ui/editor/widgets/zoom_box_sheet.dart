import 'package:material_ui/material_ui.dart';

import '../../../domain/models/zoom_box.dart';
import '../view_models/zoom_box_view_model.dart';

/// Opens the zoom box's settings: whether it moves on by itself and how
/// soon, and how far down the next line is on paper without lines.
Future<void> showZoomBoxSettings(
  BuildContext context,
  ZoomBoxViewModel zoomBox,
) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (context) => ListenableBuilder(
    listenable: zoomBox,
    builder: (context, _) => _ZoomBoxSettings(zoomBox: zoomBox),
  ),
);

class _ZoomBoxSettings extends StatelessWidget {
  const _ZoomBoxSettings({required this.zoomBox});

  final ZoomBoxViewModel zoomBox;

  /// Waits go up in tenths of a second, and lines by a millimeter.
  static const _step = 100;

  static String _seconds(double milliseconds) =>
      '${(milliseconds / 1000).toStringAsFixed(1)} seconds';

  @override
  Widget build(BuildContext context) {
    final settings = zoomBox.settings;
    final pause = settings.pause.inMilliseconds.toDouble();
    final shortest = ZoomBoxSettings.minPause.inMilliseconds;
    final longest = ZoomBoxSettings.maxPause.inMilliseconds;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              title: const Text('Move on by itself'),
              subtitle: const Text(
                'Once you write in the shaded part at the end, the box moves '
                'along the line, and at the end of the line to the next one.',
              ),
              value: settings.movesOn,
              onChanged: zoomBox.setMovesOn,
            ),
            _Choice(
              name: 'How long it waits',
              value: pause,
              least: shortest.toDouble(),
              most: longest.toDouble(),
              divisions: (longest - shortest) ~/ _step,
              text: _seconds,
              onChanged: settings.movesOn
                  ? (value) =>
                        zoomBox.setPause(Duration(milliseconds: value.round()))
                  : null,
              onDone: zoomBox.save,
            ),
            const Divider(indent: 24, endIndent: 24),
            _Choice(
              name: 'Next line on blank pages',
              about:
                  'How far down the next line is on blank pages and PDFs. '
                  'Lined paper has its own lines.',
              value: settings.lineMm,
              least: ZoomBoxSettings.minLineMm,
              most: ZoomBoxSettings.maxLineMm,
              divisions: (ZoomBoxSettings.maxLineMm - ZoomBoxSettings.minLineMm)
                  .round(),
              text: (value) => '${value.round()} mm',
              onChanged: zoomBox.setLineMm,
              onDone: zoomBox.save,
            ),
          ],
        ),
      ),
    );
  }
}

/// A slider with its name and value above it.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.name,
    this.about,
    required this.value,
    required this.least,
    required this.most,
    required this.divisions,
    required this.text,
    required this.onChanged,
    required this.onDone,
  });

  final String name;
  final String? about;
  final double value;
  final double least;
  final double most;
  final int divisions;
  final String Function(double value) text;
  final ValueChanged<double>? onChanged;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final texts = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
          child: Row(
            children: [
              Expanded(child: Text(name, style: texts.bodyLarge)),
              const SizedBox(width: 12),
              Text(text(value), style: texts.bodyMedium),
            ],
          ),
        ),
        if (about case final about?)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 0),
            child: Text(about, style: texts.bodyMedium),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Slider(
            value: value.clamp(least, most),
            min: least,
            max: most,
            divisions: divisions,
            label: text(value),
            semanticFormatterCallback: (value) => '$name: ${text(value)}',
            onChanged: onChanged,
            onChangeEnd: (_) => onDone(),
          ),
        ),
      ],
    );
  }
}
