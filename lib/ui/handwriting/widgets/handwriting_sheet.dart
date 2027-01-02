import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/text_preferences.dart';
import '../../core/layout/window_size.dart';
import '../../core/list_field.dart';
import '../../core/problem_text.dart';
import '../../core/sheet.dart';
import '../../editor/widgets/text_choices.dart' show TextBusy;
import '../view_models/handwriting_download_view_model.dart';

/// Asks for the language the user writes in by hand and downloads it, so the
/// app can read that. [why] is what for, up to "the app needs a small
/// download". It starts with [language], or else with the one that's picked
/// already.
///
/// Returns true once it can be read, false if the user goes on without, which
/// they can when there's a button called [without], and null if they close it.
Future<bool?> showHandwritingSheet(
  BuildContext context, {
  required String why,
  String? without,
  String? language,
}) {
  final screen = context;
  return showSheet<bool>(
    context,
    builder: (_) => ChangeNotifierProvider(
      create: (_) => HandwritingDownloadViewModel(
        handwritingRepository: screen.read(),
        settingsRepository: screen.read(),
        language: language,
      ),
      child: _HandwritingSheet(why: why, without: without),
    ),
  );
}

class _HandwritingSheet extends StatelessWidget {
  const _HandwritingSheet({required this.why, required this.without});

  final String why;
  final String? without;

  Future<void> _download(BuildContext context) async {
    final viewModel = context.read<HandwritingDownloadViewModel>();
    final canRead = await viewModel.download();
    // The user may have closed it meanwhile.
    if (canRead && context.mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<HandwritingDownloadViewModel>();
    final language = viewModel.language;
    final name = viewModel.languageName;
    final isBusy = language == null || viewModel.isDownloading;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        sheetMargin,
        0,
        sheetMargin,
        sheetMargin + coveredBottom(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Download a language first',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          Text(
            '$why the app needs a small download, once (about 20 MB). Your '
            '${deviceName(context)} then reads your writing by itself, also '
            'without internet.',
          ),
          const SizedBox(height: 16),
          if (language != null)
            ListField<String>(
              label: 'I write in',
              icon: LucideIcons.languages,
              picked: language,
              items: [
                for (final each in handwritingLanguages)
                  DropdownMenuItem(
                    value: each.tag,
                    child: Text(each.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onPicked: isBusy ? null : viewModel.pick,
            ),
          const SizedBox(height: 16),
          if (viewModel.isDownloading) ...[
            TextBusy('Downloading $name…'),
            const SizedBox(height: 16),
          ] else if (viewModel.hasFailed) ...[
            ProblemText(
              "Couldn't download $name. Check your internet connection, then "
              'try again.',
              isPage: true,
            ),
            const SizedBox(height: 16),
          ],
          OverflowBar(
            alignment: MainAxisAlignment.end,
            overflowAlignment: OverflowBarAlignment.end,
            overflowDirection: VerticalDirection.up,
            spacing: 8,
            children: [
              TextButton(
                onPressed: () =>
                    Navigator.pop(context, without == null ? null : false),
                child: Text(without ?? 'Cancel'),
              ),
              FilledButton(
                onPressed: isBusy ? null : () => _download(context),
                child: Text(viewModel.isReady ? 'Use $name' : 'Download'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
