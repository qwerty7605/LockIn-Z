import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/writing_sound_kind.dart';
import '../../core/layout/window_size.dart';
import '../../core/sheet.dart';
import '../view_models/writing_settings.dart';

const _noSound = 'No sound';

/// What [sound] is called in the list of [tool]. Its own is the standard one:
/// "Pencil" beside the pencil would say nothing.
String _nameOf(SoundingTool tool, WritingSoundKind? sound) => sound == null
    ? _noSound
    : sound == tool.ownSound
    ? 'Standard'
    : sound.label;

/// Opens the list of tools, each with the sound it makes.
Future<void> showWritingSoundsSheet(
  BuildContext context,
  WritingSettings viewModel,
) => _showList(
  context,
  viewModel,
  title: 'Writing sounds',
  children: (context) => [
    for (final tool in SoundingTool.values)
      ListTile(
        title: Text(tool.label),
        subtitle: Text(_nameOf(tool, viewModel.writingSoundOf(tool))),
        trailing: const Icon(LucideIcons.chevronRight),
        onTap: () => _showSoundsOf(context, viewModel, tool),
      ),
  ],
);

/// Opens the sounds [tool] can make. Like a list of ringtones, it stays open
/// as they're picked and heard.
Future<void> _showSoundsOf(
  BuildContext context,
  WritingSettings viewModel,
  SoundingTool tool,
) => _showList(
  context,
  viewModel,
  title: '${tool.label} sound',
  children: (context) {
    final picked = viewModel.writingSoundOf(tool);
    return [
      RadioGroup<String>(
        groupValue: picked?.name ?? _noSound,
        onChanged: (name) => name == null
            // The one picked already was tapped, to hear it again.
            ? viewModel.playWritingSound(picked)
            : viewModel.setWritingSoundOf(
                tool,
                WritingSoundKind.values.asNameMap()[name],
              ),
        child: Column(
          children: [
            for (final sound in {
              tool.ownSound,
              ...WritingSoundKind.values,
              null,
            })
              RadioListTile(
                contentPadding: sheetRowFromChoice,
                toggleable: true,
                value: sound?.name ?? _noSound,
                title: Text(_nameOf(tool, sound)),
              ),
          ],
        ),
      ),
    ];
  },
);

Future<void> _showList(
  BuildContext context,
  WritingSettings viewModel, {
  required String title,
  required List<Widget> Function(BuildContext context) children,
}) => showSheet<void>(
  context,
  // The sheet is outside the view model's provider, so it listens to it
  // directly.
  builder: (context) => ListenableBuilder(
    listenable: viewModel,
    builder: (context, _) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetTitle(title),
        Flexible(
          child: SingleChildScrollView(
            padding: EdgeInsets.only(bottom: 16 + coveredBottom(context)),
            child: Column(children: children(context)),
          ),
        ),
      ],
    ),
  ),
);
