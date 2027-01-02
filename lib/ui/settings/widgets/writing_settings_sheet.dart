import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/sheet.dart';
import '../../editor/widgets/drawing_settings.dart';
import '../view_models/writing_settings_view_model.dart';

/// Opens the settings for writing and drawing. An open notebook has the same
/// ones under + on its toolbar.
Future<void> showWritingSettingsSheet(BuildContext context) => showSheet<void>(
  context,
  builder: (context) => ChangeNotifierProvider(
    create: (context) => WritingSettingsViewModel(
      settingsRepository: context.read(),
      handwritingRepository: context.read(),
      writingSoundRepository: context.read(),
    ),
    child: Consumer<WritingSettingsViewModel>(
      builder: (context, viewModel, _) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetTitle('Writing and gestures'),
          if (!viewModel.isLoading)
            Flexible(child: DrawingSettings(viewModel: viewModel)),
        ],
      ),
    ),
  ),
);
