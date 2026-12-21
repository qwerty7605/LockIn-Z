import 'package:material_ui/material_ui.dart';

import '../../../domain/models/tool_preferences.dart';
import '../view_models/editor_view_model.dart';
import 'tool_bar.dart';

/// Opens the settings for drawing: the sound of writing, turning strokes
/// into perfect shapes by holding still, tools that draw only straight
/// lines, and the tool the pen's side button picks.
Future<void> showDrawingSettings(
  BuildContext context,
  EditorViewModel viewModel,
) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  // The sheet is outside the editor's provider, so it listens to the view
  // model directly.
  builder: (context) => ListenableBuilder(
    listenable: viewModel,
    builder: (context, _) => _DrawingSettings(viewModel: viewModel),
  ),
);

class _DrawingSettings extends StatelessWidget {
  const _DrawingSettings({required this.viewModel});

  final EditorViewModel viewModel;

  /// Hold times go up in tenths of a second.
  static const _step = 100;

  @override
  Widget build(BuildContext context) {
    final texts = Theme.of(context).textTheme;
    final holds = viewModel.holdForShapes;
    final time = viewModel.holdTime.inMilliseconds;
    final shortest = ToolPreferences.minHoldTime.inMilliseconds;
    final longest = ToolPreferences.maxHoldTime.inMilliseconds;
    final label = '${(time / 1000).toStringAsFixed(1)} seconds';
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              title: const Text('Writing sound'),
              subtitle: const Text(
                'The sound of writing on paper as you write: the pencil, '
                'the pens and the markers each sound like themselves. Quiet '
                'while recording.',
              ),
              value: viewModel.writingSound,
              onChanged: viewModel.setWritingSound,
            ),
            if (viewModel.writingSound)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Text('Volume', style: texts.bodyLarge),
                    ),
                    Expanded(
                      child: Slider(
                        value: viewModel.writingSoundVolume,
                        divisions: 10,
                        label:
                            '${(viewModel.writingSoundVolume * 100).round()}%',
                        semanticFormatterCallback: (value) =>
                            'Writing sound volume ${(value * 100).round()}%',
                        onChanged: viewModel.setWritingSoundVolume,
                      ),
                    ),
                  ],
                ),
              ),
            const Divider(indent: 24, endIndent: 24),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              title: const Text('Hold for a perfect shape'),
              subtitle: const Text(
                "Draw a line, circle, box or triangle, then hold still "
                "without lifting. It becomes a perfect one. Keep holding and "
                'drag to change its size.',
              ),
              value: holds,
              onChanged: viewModel.setHoldForShapes,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text('How long to hold', style: texts.bodyLarge),
                  ),
                  Text(label, style: texts.bodyMedium),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Slider(
                value: time.toDouble(),
                min: shortest.toDouble(),
                max: longest.toDouble(),
                divisions: (longest - shortest) ~/ _step,
                label: label,
                semanticFormatterCallback: (value) =>
                    'Hold for ${(value / 1000).toStringAsFixed(1)} seconds',
                onChanged: holds
                    ? (value) => viewModel.setHoldTime(
                        Duration(milliseconds: value.round()),
                      )
                    : null,
              ),
            ),
            const Divider(indent: 24, endIndent: 24),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Text('Always draw straight lines', style: texts.bodyLarge),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                'For underlining and highlighting. Nearly level lines become '
                'perfectly level.',
                style: texts.bodyMedium,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Wrap(
                spacing: 8,
                children: [
                  for (final tool in EditorTool.values)
                    if (tool.drawsFreely)
                      FilterChip(
                        avatar: Icon(tool.icon, size: 18),
                        // The avatar stays, so the chip doesn't look alike
                        // for every tool that's on.
                        showCheckmark: false,
                        label: Text(tool.label),
                        selected: viewModel.drawsStraight(tool),
                        onSelected: (value) =>
                            viewModel.setDrawsStraight(tool, value),
                      ),
                ],
              ),
            ),
            const Divider(indent: 24, endIndent: 24),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Text('Pen button', style: texts.bodyLarge),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                'Hold the button on the side of your pen while you touch the '
                'page to use this tool. Let go, and you are back to the tool '
                "you had. Only for pens with a button that your tablet knows "
                'as a pen.',
                style: texts.bodyMedium,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final tool in penButtonTools)
                    ChoiceChip(
                      avatar: Icon(tool.icon, size: 18),
                      showCheckmark: false,
                      label: Text(tool.label),
                      selected: viewModel.penButton == tool,
                      onSelected: (_) => viewModel.setPenButton(tool),
                    ),
                  ChoiceChip(
                    label: const Text('Nothing'),
                    selected: viewModel.penButton == null,
                    onSelected: (_) => viewModel.setPenButton(null),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The tools the pen's side button can switch to.
const penButtonTools = [
  EditorTool.eraser,
  EditorTool.lasso,
  EditorTool.highlighter,
  EditorTool.pen,
  EditorTool.pencil,
  EditorTool.brush,
  EditorTool.tape,
  EditorTool.shapes,
];
